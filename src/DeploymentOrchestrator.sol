// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./interfaces/IDeploymentOrchestrator.sol";
import "./interfaces/IDependencyResolver.sol";
import "./interfaces/IAddressRegistry.sol";
import "./interfaces/IRollbackManager.sol";
import "./interfaces/IDeploymentState.sol";
import "./libraries/DeploymentErrors.sol";

/**
 * @title DeploymentOrchestrator
 * @dev Main orchestrator contract for managing complex multi-contract deployment sequences
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DeploymentErrors for string;

    IDependencyResolver public dependencyResolver;
    IAddressRegistry public addressRegistry;
    IRollbackManager public rollbackManager;
    IDeploymentState public deploymentState;

    mapping(bytes32 => DeploymentConfig) private deploymentConfigs;
    mapping(address => bool) public authorizedDeployers;
    address public owner;

    modifier onlyOwner() {
        if (msg.sender != owner) revert DeploymentErrors.Unauthorized(msg.sender);
        _;
    }

    modifier onlyAuthorized() {
        if (!authorizedDeployers[msg.sender] && msg.sender != owner) {
            revert DeploymentErrors.Unauthorized(msg.sender);
        }
        _;
    }

    constructor(
        address _dependencyResolver,
        address _addressRegistry,
        address _rollbackManager,
        address _deploymentState
    ) {
        if (_dependencyResolver == address(0)) revert DeploymentErrors.InvalidAddress("dependencyResolver");
        if (_addressRegistry == address(0)) revert DeploymentErrors.InvalidAddress("addressRegistry");
        if (_rollbackManager == address(0)) revert DeploymentErrors.InvalidAddress("rollbackManager");
        if (_deploymentState == address(0)) revert DeploymentErrors.InvalidAddress("deploymentState");

        dependencyResolver = IDependencyResolver(_dependencyResolver);
        addressRegistry = IAddressRegistry(_addressRegistry);
        rollbackManager = IRollbackManager(_rollbackManager);
        deploymentState = IDeploymentState(_deploymentState);
        owner = msg.sender;
        authorizedDeployers[msg.sender] = true;
    }

    /**
     * @dev Register a deployment configuration
     */
    function registerDeployment(
        bytes32 deploymentId,
        DeploymentConfig calldata config
    ) external onlyAuthorized {
        if (deploymentId == bytes32(0)) revert DeploymentErrors.InvalidDeploymentId();
        if (config.contractNames.length == 0) revert DeploymentErrors.EmptyDeploymentConfig();
        if (config.contractNames.length != config.bytecodes.length) {
            revert DeploymentErrors.ConfigLengthMismatch();
        }

        // Validate that deployment doesn't already exist or is not in progress
        IDeploymentState.DeploymentStatus status = deploymentState.getDeploymentStatus(deploymentId);
        if (status == IDeploymentState.DeploymentStatus.InProgress) {
            revert DeploymentErrors.DeploymentInProgress(deploymentId);
        }
        if (status == IDeploymentState.DeploymentStatus.Completed) {
            revert DeploymentErrors.DeploymentAlreadyCompleted(deploymentId);
        }

        deploymentConfigs[deploymentId] = config;
        deploymentState.setDeploymentStatus(deploymentId, IDeploymentState.DeploymentStatus.Registered);
        
        emit DeploymentRegistered(deploymentId, config.contractNames.length);
    }

    /**
     * @dev Execute a deployment sequence
     */
    function executeDeployment(bytes32 deploymentId) external onlyAuthorized {
        DeploymentConfig storage config = deploymentConfigs[deploymentId];
        if (config.contractNames.length == 0) revert DeploymentErrors.DeploymentNotFound(deploymentId);

        IDeploymentState.DeploymentStatus status = deploymentState.getDeploymentStatus(deploymentId);
        if (status != IDeploymentState.DeploymentStatus.Registered) {
            if (status == IDeploymentState.DeploymentStatus.InProgress) {
                revert DeploymentErrors.DeploymentInProgress(deploymentId);
            }
            if (status == IDeploymentState.DeploymentStatus.Completed) {
                revert DeploymentErrors.DeploymentAlreadyCompleted(deploymentId);
            }
            revert DeploymentErrors.InvalidDeploymentState(deploymentId);
        }

        deploymentState.setDeploymentStatus(deploymentId, IDeploymentState.DeploymentStatus.InProgress);
        
        try this._executeDeploymentInternal(deploymentId, config) {
            deploymentState.setDeploymentStatus(deploymentId, IDeploymentState.DeploymentStatus.Completed);
            emit DeploymentCompleted(deploymentId);
        } catch {
            deploymentState.setDeploymentStatus(deploymentId, IDeploymentState.DeploymentStatus.Failed);
            emit DeploymentFailed(deploymentId);
            revert DeploymentErrors.DeploymentExecutionFailed(deploymentId);
        }
    }

    /**
     * @dev Internal deployment execution logic
     */
    function _executeDeploymentInternal(
        bytes32 deploymentId,
        DeploymentConfig memory config
    ) external {
        if (msg.sender != address(this)) revert DeploymentErrors.Unauthorized(msg.sender);

        // Create checkpoint for potential rollback
        rollbackManager.createCheckpoint(deploymentId);

        // Resolve deployment order
        string[] memory orderedNames = dependencyResolver.resolveDeploymentOrder(
            config.contractNames,
            config.dependencies
        );

        // Deploy contracts in resolved order
        for (uint256 i = 0; i < orderedNames.length; i++) {
            string memory contractName = orderedNames[i];
            
            // Find the bytecode for this contract
            bytes memory bytecode;
            bool found = false;
            for (uint256 j = 0; j < config.contractNames.length; j++) {
                if (keccak256(bytes(config.contractNames[j])) == keccak256(bytes(contractName))) {
                    bytecode = config.bytecodes[j];
                    found = true;
                    break;
                }
            }
            
            if (!found) revert DeploymentErrors.ContractNotFound(contractName);
            
            // Deploy the contract
            address deployedAddress = _deployContract(bytecode, contractName);
            
            // Register the deployed address
            addressRegistry.setAddress(contractName, deployedAddress);
            
            emit ContractDeployed(deploymentId, contractName, deployedAddress);
        }
    }

    /**
     * @dev Deploy a single contract using CREATE2 for deterministic addresses
     */
    function _deployContract(bytes memory bytecode, string memory contractName) internal returns (address) {
        bytes32 salt = keccak256(abi.encodePacked(contractName, block.timestamp));
        address deployedAddress;
        
        assembly {
            deployedAddress := create2(0, add(bytecode, 0x20), mload(bytecode), salt)
        }
        
        if (deployedAddress == address(0)) {
            revert DeploymentErrors.ContractDeploymentFailed(contractName);
        }
        
        return deployedAddress;
    }

    /**
     * @dev Rollback a failed deployment
     */
    function rollbackDeployment(bytes32 deploymentId) external onlyAuthorized {
        IDeploymentState.DeploymentStatus status = deploymentState.getDeploymentStatus(deploymentId);
        if (status != IDeploymentState.DeploymentStatus.Failed) {
            revert DeploymentErrors.InvalidDeploymentState(deploymentId);
        }

        rollbackManager.executeRollback(deploymentId);
        deploymentState.setDeploymentStatus(deploymentId, IDeploymentState.DeploymentStatus.RolledBack);
        
        emit DeploymentRolledBack(deploymentId);
    }

    /**
     * @dev Add an authorized deployer
     */
    function addAuthorizedDeployer(address deployer) external onlyOwner {
        if (deployer == address(0)) revert DeploymentErrors.InvalidAddress("deployer");
        authorizedDeployers[deployer] = true;
        emit AuthorizedDeployerAdded(deployer);
    }

    /**
     * @dev Remove an authorized deployer
     */
    function removeAuthorizedDeployer(address deployer) external onlyOwner {
        authorizedDeployers[deployer] = false;
        emit AuthorizedDeployerRemoved(deployer);
    }

    /**
     * @dev Get deployment configuration
     */
    function getDeploymentConfig(bytes32 deploymentId) 
        external 
        view 
        returns (DeploymentConfig memory) 
    {
        return deploymentConfigs[deploymentId];
    }

    /**
     * @dev Check if a deployment exists
     */
    function deploymentExists(bytes32 deploymentId) external view returns (bool) {
        return deploymentConfigs[deploymentId].contractNames.length > 0;
    }
}