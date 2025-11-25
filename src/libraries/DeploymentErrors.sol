// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Custom error definitions for the deployment orchestrator system
 */
library DeploymentErrors {
    // Dependency Resolution Errors
    error CircularDependency();
    error DuplicateContract(string contractName);
    error ContractNotRegistered();
    error SelfDependency(string contractName);
    error InvalidDependencyChain(string from, string to);
    error EmptyDependencyGraph();
    
    // Deployment Errors
    error DeploymentFailed(string contractName, string reason);
    error ContractAlreadyDeployed(string contractName);
    error DeploymentNotStarted();
    error DeploymentInProgress();
    error DeploymentAlreadyCompleted();
    error InvalidDeploymentState(uint8 expected, uint8 actual);
    error DeploymentTimeout(string contractName, uint256 timeoutSeconds);
    
    // Address Registry Errors
    error AddressAlreadyRegistered(string name);
    error AddressNotFound(string name);
    error InvalidAddress(address addr);
    error RegistryLocked();
    error UnauthorizedRegistryAccess(address caller);
    
    // Rollback Errors
    error RollbackFailed(string contractName, string reason);
    error NoRollbackDataAvailable();
    error RollbackNotSupported(string contractName);
    error InvalidRollbackState();
    error RollbackTimeout(uint256 timeoutSeconds);
    error PartialRollbackFailure(string[] failedContracts);
    
    // State Management Errors
    error InvalidStateTransition(uint8 from, uint8 to);
    error StateUpdateFailed(string reason);
    error ConcurrentStateModification();
    error StateCorruption(string details);
    
    // Configuration Errors
    error InvalidConfiguration(string parameter);
    error MissingRequiredParameter(string parameter);
    error ConfigurationLocked();
    error IncompatibleVersion(string expected, string actual);
    
    // General Orchestrator Errors
    error UnauthorizedAccess(address caller, string operation);
    error SystemPaused();
    error InsufficientGas(uint256 required, uint256 available);
    error ContractSizeLimitExceeded(string contractName, uint256 size, uint256 limit);
    error InitializationFailed(string component, string reason);
    error ResourceExhausted(string resource);
}