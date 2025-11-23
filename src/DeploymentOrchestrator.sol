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

contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DependencyResolver for DependencyResolver.Graph;
    using AddressRegistry for AddressRegistry.Registry;
    using RollbackManager for RollbackManager.State;
    using DeploymentState for DeploymentState.Manager;

    DependencyResolver.Graph private dependencyGraph;
    AddressRegistry.Registry private addressRegistry;
    RollbackManager.State private rollbackManager;
    DeploymentState.Manager private deploymentState;

    address public immutable owner;
    bool private deploymentInProgress;
    uint256 private currentDeploymentId;
    mapping(bytes32 => bool) private pendingAddressInjections;

    modifier onlyOwner() {
        if (msg.sender != owner) revert DeploymentErrors.Unauthorized(msg.sender);
        _;
    }

    modifier notInProgress() {
        if (deploymentInProgress) revert DeploymentErrors.DeploymentInProgress();
        _;
    }

    modifier inProgress() {
        if (!deploymentInProgress) revert DeploymentErrors.NoDeploymentInProgress();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    function addContract(bytes32 contractId, bytes memory bytecode, bytes32[] calldata dependencies) external onlyOwner notInProgress {
        if (contractId == bytes32(0)) revert DeploymentErrors.InvalidContractId();
        if (bytecode.length == 0) revert DeploymentErrors.EmptyBytecode();
        
        dependencyGraph.addNode(contractId, dependencies);
        deploymentState.addContract(contractId, bytecode);
        
        emit ContractAdded(contractId, dependencies.length);
    }

    function startDeployment() external onlyOwner notInProgress {
        if (dependencyGraph.isEmpty()) revert DeploymentErrors.NoContractsTodeploy();
        
        bytes32[] memory deploymentOrder = dependencyGraph.resolve();
        deploymentInProgress = true;
        currentDeploymentId = block.timestamp;
        
        rollbackManager.startDeployment(currentDeploymentId);
        
        emit DeploymentStarted(currentDeploymentId, deploymentOrder.length);
        
        _executeDeployment(deploymentOrder);
    }

    function _executeDeployment(bytes32[] memory deploymentOrder) internal {
        for (uint256 i = 0; i < deploymentOrder.length; i++) {
            bytes32 contractId = deploymentOrder[i];
            
            try this._deployContract(contractId) returns (address deployedAddress) {
                addressRegistry.registerAddress(contractId, deployedAddress);
                rollbackManager.recordDeployment(contractId, deployedAddress);
                
                // Wait for address injection to complete before proceeding
                _waitForAddressInjection(contractId);
                
                emit ContractDeployed(contractId, deployedAddress);
            } catch Error(string memory reason) {
                _handleDeploymentFailure(contractId, reason);
                return;
            } catch {
                _handleDeploymentFailure(contractId, "Unknown deployment error");
                return;
            }
        }
        
        deploymentInProgress = false;
        emit DeploymentCompleted(currentDeploymentId);
    }

    function _deployContract(bytes32 contractId) external returns (address) {
        if (msg.sender != address(this)) revert DeploymentErrors.Unauthorized(msg.sender);
        
        bytes memory bytecode = deploymentState.getBytecode(contractId);
        bytes memory modifiedBytecode = _injectAddresses(contractId, bytecode);
        
        address deployedAddress;
        assembly {
            deployedAddress := create2(0, add(modifiedBytecode, 0x20), mload(modifiedBytecode), contractId)
        }
        
        if (deployedAddress == address(0)) {
            revert DeploymentErrors.DeploymentFailed(contractId);
        }
        
        return deployedAddress;
    }

    function _injectAddresses(bytes32 contractId, bytes memory bytecode) internal returns (bytes memory) {
        bytes32[] memory dependencies = dependencyGraph.getDependencies(contractId);
        bytes memory modifiedBytecode = bytecode;
        
        // Mark injection as pending
        bytes32 injectionKey = keccak256(abi.encodePacked(contractId, currentDeploymentId));
        pendingAddressInjections[injectionKey] = true;
        
        for (uint256 i = 0; i < dependencies.length; i++) {
            address dependencyAddress = addressRegistry.getAddress(dependencies[i]);
            if (dependencyAddress == address(0)) {
                revert DeploymentErrors.DependencyNotDeployed(dependencies[i]);
            }
            
            // Replace placeholder with actual address
            bytes32 placeholder = keccak256(abi.encodePacked("PLACEHOLDER_", dependencies[i]));
            modifiedBytecode = _replacePlaceholder(modifiedBytecode, placeholder, dependencyAddress);
        }
        
        // Mark injection as complete
        pendingAddressInjections[injectionKey] = false;
        
        return modifiedBytecode;
    }

    function _waitForAddressInjection(bytes32 contractId) internal view {
        bytes32 injectionKey = keccak256(abi.encodePacked(contractId, currentDeploymentId));
        
        // Simple spinlock - in production, this should use a more sophisticated mechanism
        uint256 maxWait = 100;
        uint256 waited = 0;
        
        while (pendingAddressInjections[injectionKey] && waited < maxWait) {
            waited++;
        }
        
        if (pendingAddressInjections[injectionKey]) {
            revert DeploymentErrors.AddressInjectionTimeout(contractId);
        }
    }

    function _replacePlaceholder(bytes memory bytecode, bytes32 placeholder, address replacement) internal pure returns (bytes memory) {
        bytes20 replacementBytes = bytes20(replacement);
        
        for (uint256 i = 0; i <= bytecode.length - 32; i++) {
            bytes32 currentBytes;
            assembly {
                currentBytes := mload(add(add(bytecode, 0x20), i))
            }
            
            if (currentBytes == placeholder) {
                // Replace with address (right-padded to 32 bytes)
                assembly {
                    mstore(add(add(bytecode, 0x20), i), shl(96, replacementBytes))
                }
                break;
            }
        }
        
        return bytecode;
    }

    function _handleDeploymentFailure(bytes32 failedContract, string memory reason) internal {
        emit DeploymentFailed(currentDeploymentId, failedContract, reason);
        
        try rollbackManager.executeRollback() {
            deploymentInProgress = false;
            emit DeploymentRolledBack(currentDeploymentId);
        } catch {
            emit RollbackFailed(currentDeploymentId);
        }
    }

    function rollback() external onlyOwner inProgress {
        rollbackManager.executeRollback();
        deploymentInProgress = false;
        emit DeploymentRolledBack(currentDeploymentId);
    }

    function getDeploymentOrder() external view returns (bytes32[] memory) {
        return dependencyGraph.resolve();
    }

    function getContractAddress(bytes32 contractId) external view returns (address) {
        return addressRegistry.getAddress(contractId);
    }

    function isDeploymentInProgress() external view returns (bool) {
        return deploymentInProgress;
    }

    function getCurrentDeploymentId() external view returns (uint256) {
        return currentDeploymentId;
    }

    function clearState() external onlyOwner notInProgress {
        dependencyGraph.clear();
        addressRegistry.clear();
        rollbackManager.clear();
        deploymentState.clear();
        
        emit StateCleared();
    }
}