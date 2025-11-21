// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title DeploymentErrors
 * @notice Custom error definitions for deployment orchestration
 */
library DeploymentErrors {
    // Access control errors
    error UnauthorizedAccess(address caller);
    error OrchestratorLocked();
    
    // Contract validation errors
    error InvalidContractName(string name);
    error InvalidBytecode();
    error ContractAlreadyExists(string name);
    error ContractNotFound(string name);
    
    // Dependency errors
    error CircularDependency(string contractName);
    error DependencyNotDeployed(string dependencyName);
    error InvalidDependency(string dependency);
    
    // Deployment errors
    error DeploymentFailed(string contractName);
    error DeploymentSequenceFailed(string reason);
    error NoContractsTodeploy();
    error DeploymentInProgress();
    error DeploymentNotStarted();
    
    // State errors
    error InvalidStateTransition(uint8 from, uint8 to);
    error StateAlreadyInitialized();
    
    // Rollback errors
    error RollbackFailed(string reason);
    error NothingToRollback();
    error RollbackNotSupported();
    
    // Registry errors
    error AddressNotSet(string name);
    error InvalidAddress(address addr);
    error RegistryFull();
    
    // General errors
    error InvalidInput(string parameter);
    error OperationNotAllowed(string operation);
    error InsufficientGas();
}