// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Custom error definitions for the deployment orchestrator
 */
library DeploymentErrors {
    // Dependency Resolution Errors
    error CircularDependency();
    error DependencyNotFound(bytes32 contractId);
    error InvalidDeploymentOrder();
    error DuplicateContract(bytes32 contractId);
    error ContractNotFound(bytes32 contractId);

    // Deployment Errors  
    error DeploymentFailed(bytes32 contractId, string reason);
    error ContractAlreadyDeployed(bytes32 contractId);
    error DependenciesNotMet(bytes32 contractId, bytes32[] missingDeps);
    error InvalidConstructorArgs(bytes32 contractId);
    error InsufficientGas(bytes32 contractId, uint256 required, uint256 available);
    error DeploymentNotStarted();
    error DeploymentAlreadyStarted();
    error DeploymentCompleted();

    // Address Registry Errors
    error AddressNotSet(bytes32 contractId);
    error InvalidAddress(address addr);
    error RegistryLocked();
    error AddressAlreadySet(bytes32 contractId, address existingAddress);

    // Rollback Errors
    error RollbackFailed(bytes32 contractId, string reason);
    error NoRollbackAvailable();
    error RollbackAlreadyInProgress();
    error InvalidRollbackState();
    error RollbackNotPermitted(bytes32 contractId);

    // State Management Errors
    error InvalidStateTransition(uint8 from, uint8 to);
    error OperationNotAllowed(uint8 currentState);
    error StateNotFound(bytes32 deploymentId);
    error UnauthorizedAccess(address caller);

    // Gas and Resource Errors
    error InsufficientBalance(uint256 required, uint256 available);
    error GasLimitExceeded(uint256 gasUsed, uint256 gasLimit);
    error TimeoutExceeded(uint256 elapsed, uint256 timeout);

    // Configuration Errors
    error InvalidConfiguration(string parameter);
    error MissingRequiredParameter(string parameter);
    error ParameterOutOfRange(string parameter, uint256 value, uint256 min, uint256 max);
}