// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./interfaces/IDeploymentOrchestrator.sol";
import "./interfaces/IDependencyResolver.sol";
import "./interfaces/IAddressRegistry.sol";
import "./interfaces/IRollbackManager.sol";
import "./interfaces/IDeploymentState.sol";
import "./libraries/DeploymentErrors.sol";
import "./libraries/DependencyResolver.sol";
import "./libraries/AddressRegistry.sol";
import "./libraries/RollbackManager.sol";
import "./libraries/DeploymentState.sol";

/**
 * @title DeploymentOrchestrator
 * @dev Main orchestrator contract for managing complex multi-contract deployments
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DependencyResolver for DependencyResolver.DependencyGraph;
    using AddressRegistry for AddressRegistry.Registry;
    using RollbackManager for RollbackManager.RollbackData;
    using DeploymentState for DeploymentState.State;

    /// @dev State variables packed for gas optimization
    struct OrchestratorStorage {
        DependencyResolver.DependencyGraph dependencies;
        AddressRegistry.Registry addresses;
        RollbackManager.RollbackData rollback;
        DeploymentState.State state;
        bool locked;
        address owner;
    }

    OrchestratorStorage private _storage;

    /// @dev Gas-optimized events
    event DeploymentStarted(bytes32 indexed deploymentId, uint256 contractCount);
    event ContractDeployed(bytes32 indexed contractName, address contractAddress);
    event DeploymentCompleted(bytes32 indexed deploymentId);
    event DeploymentFailed(bytes32 indexed deploymentId, string reason);

    modifier onlyOwner() {
        if (msg.sender != _storage.owner) {
            revert DeploymentErrors.Unauthorized();
        }
        _;
    }

    modifier nonReentrant() {
        if (_storage.locked) {
            revert DeploymentErrors.ReentrancyDetected();
        }
        _storage.locked = true;
        _;
        _storage.locked = false;
    }

    modifier validDeploymentId(bytes32 deploymentId) {
        if (deploymentId == bytes32(0)) {
            revert DeploymentErrors.InvalidDeploymentId();
        }
        _;
    }

    constructor() {
        _storage.owner = msg.sender;
        _storage.state.initialize();
    }

    /**
     * @dev Registers a contract with its dependencies - optimized for gas
     */
    function registerContract(
        bytes32 contractName,
        bytes32[] calldata dependencies
    ) external override onlyOwner {
        if (contractName == bytes32(0)) {
            revert DeploymentErrors.InvalidContractName();
        }

        // Use unchecked block for gas optimization where safe
        unchecked {
            for (uint256 i = 0; i < dependencies.length; ++i) {
                if (dependencies[i] == bytes32(0)) {
                    revert DeploymentErrors.InvalidDependency();
                }
            }
        }

        _storage.dependencies.addContract(contractName, dependencies);
        emit ContractRegistered(contractName, dependencies);
    }

    /**
     * @dev Starts deployment with improved error handling
     */
    function startDeployment(
        bytes32 deploymentId
    ) external override onlyOwner nonReentrant validDeploymentId(deploymentId) {
        if (_storage.state.isActive()) {
            revert DeploymentErrors.DeploymentAlreadyActive();
        }

        bytes32[] memory deploymentOrder;
        try _storage.dependencies.resolveOrder() returns (bytes32[] memory order) {
            deploymentOrder = order;
        } catch {
            revert DeploymentErrors.CircularDependencyDetected();
        }

        if (deploymentOrder.length == 0) {
            revert DeploymentErrors.NoContractsTodeploy();
        }

        _storage.state.start(deploymentId, deploymentOrder);
        _storage.rollback.initialize(deploymentId);
        
        emit DeploymentStarted(deploymentId, deploymentOrder.length);
    }

    /**
     * @dev Deploys next contract with gas-optimized checks
     */
    function deployNext(
        address contractAddress,
        bytes calldata initData
    ) external override onlyOwner nonReentrant returns (bool completed) {
        if (!_storage.state.isActive()) {
            revert DeploymentErrors.NoActiveDeployment();
        }

        if (contractAddress == address(0)) {
            revert DeploymentErrors.InvalidContractAddress();
        }

        bytes32 currentContract = _storage.state.getCurrentContract();
        if (currentContract == bytes32(0)) {
            revert DeploymentErrors.NoContractToDeploy();
        }

        // Register address before initialization to prevent reentrancy issues
        _storage.addresses.setAddress(currentContract, contractAddress);
        _storage.rollback.addDeployment(currentContract, contractAddress);

        // Initialize contract if init data provided
        if (initData.length > 0) {
            (bool success,) = contractAddress.call(initData);
            if (!success) {
                // Rollback on initialization failure
                _rollbackDeployment("Contract initialization failed");
                return false;
            }
        }

        emit ContractDeployed(currentContract, contractAddress);

        completed = _storage.state.markCompleted(currentContract);
        if (completed) {
            _storage.state.complete();
            emit DeploymentCompleted(_storage.state.getDeploymentId());
        }
    }

    /**
     * @dev Internal rollback function with optimized cleanup
     */
    function _rollbackDeployment(string memory reason) internal {
        bytes32 deploymentId = _storage.state.getDeploymentId();
        
        try _storage.rollback.executeRollback() {
            _storage.state.reset();
            emit DeploymentFailed(deploymentId, reason);
        } catch {
            // If rollback fails, reset state but log the issue
            _storage.state.reset();
            emit DeploymentFailed(deploymentId, "Rollback failed - manual intervention required");
        }
    }

    /**
     * @dev Manual rollback with improved error handling
     */
    function rollbackDeployment() external override onlyOwner nonReentrant {
        if (!_storage.state.isActive()) {
            revert DeploymentErrors.NoActiveDeployment();
        }

        _rollbackDeployment("Manual rollback initiated");
    }

    /**
     * @dev Get contract address with gas-optimized lookup
     */
    function getContractAddress(bytes32 contractName) external view override returns (address) {
        return _storage.addresses.getAddress(contractName);
    }

    /**
     * @dev Get deployment state with single storage read
     */
    function getDeploymentState() external view override returns (DeploymentState.Status status, bytes32 deploymentId, uint256 progress, uint256 total) {
        return _storage.state.getState();
    }

    /**
     * @dev Emergency pause function
     */
    function pause() external onlyOwner {
        if (_storage.state.isActive()) {
            _rollbackDeployment("Emergency pause activated");
        }
    }

    /**
     * @dev Transfer ownership with validation
     */
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) {
            revert DeploymentErrors.InvalidOwnerAddress();
        }
        
        if (_storage.state.isActive()) {
            revert DeploymentErrors.CannotTransferDuringDeployment();
        }

        _storage.owner = newOwner;
        emit OwnershipTransferred(msg.sender, newOwner);
    }

    /// @dev Events for ownership transfer
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event ContractRegistered(bytes32 indexed contractName, bytes32[] dependencies);
}