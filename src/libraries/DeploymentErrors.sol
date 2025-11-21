// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Custom errors for deployment orchestrator
 */
library DeploymentErrors {
    // Dependency Resolution Errors
    error CircularDependency();
    error InvalidDependency();
    error SelfDependency();
    error InvalidContractId();
    error DependencyNotFound(bytes32 contractId);
    error UnresolvedDependencies(bytes32 contractId, bytes32[] missing);
    
    // Deployment Errors
    error DeploymentFailed(bytes32 contractId, string reason);
    error ContractAlreadyDeployed(bytes32 contractId);
    error DeploymentInProgress();
    error InvalidDeploymentData();
    error InsufficientGasForDeployment();
    error DeploymentTimeout(bytes32 contractId);
    
    // Address Registry Errors
    error AddressNotFound(bytes32 contractId);
    error InvalidAddress();
    error AddressAlreadyRegistered(bytes32 contractId);
    error RegistryLocked();
    
    // Rollback Errors
    error RollbackFailed(bytes32 contractId, string reason);
    error NoRollbackAvailable();
    error RollbackInProgress();
    error InvalidRollbackState();
    error CannotRollbackCompleted();
    
    // State Management Errors
    error InvalidStateTransition(uint8 from, uint8 to);
    error StateAlreadySet(bytes32 contractId);
    error UnauthorizedStateChange();
    error StateCorruption();
    
    // General Orchestrator Errors
    error Unauthorized(address caller);
    error InvalidConfiguration();
    error SystemPaused();
    error EmptyDeploymentQueue();
    error MaxDeploymentsExceeded();
}