// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Library containing custom errors for deployment operations
 */
library DeploymentErrors {
    /// @dev Thrown when a circular dependency is detected
    error CircularDependencyDetected(string contractName);
    
    /// @dev Thrown when a contract dependency is not found
    error DependencyNotFound(string contractName, string dependency);
    
    /// @dev Thrown when deployment of a contract fails
    error DeploymentFailed(string contractName, string reason);
    
    /// @dev Thrown when trying to deploy a contract that's already deployed
    error ContractAlreadyDeployed(string contractName, address existingAddress);
    
    /// @dev Thrown when an invalid deployment configuration is provided
    error InvalidDeploymentConfig(string reason);
    
    /// @dev Thrown when address injection fails
    error AddressInjectionFailed(string contractName, string targetContract);
    
    /// @dev Thrown when trying to access a non-existent checkpoint
    error CheckpointNotFound(bytes32 checkpointId);
    
    /// @dev Thrown when rollback operation fails
    error RollbackFailed(bytes32 checkpointId, string reason);
    
    /// @dev Thrown when trying to rollback to an invalid state
    error InvalidRollbackTarget(bytes32 checkpointId);
    
    /// @dev Thrown when deployment orchestration is in an invalid state
    error InvalidOrchestratorState(string currentState);
    
    /// @dev Thrown when unauthorized access is attempted
    error UnauthorizedAccess(address caller, address required);
}