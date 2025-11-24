// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Custom errors for the deployment orchestrator system
 */
library DeploymentErrors {
    // Contract registration errors
    error InvalidContractName();
    error InvalidBytecode();
    error ContractAlreadyRegistered(string name);
    error ContractNotRegistered(string name);
    
    // Dependency errors
    error CircularDependency(string contractA, string contractB);
    error UnresolvedDependency(string contract_, string dependency);
    error InvalidDependencyStructure();
    error DependencyNotDeployed(string dependency);
    
    // Deployment errors
    error DeploymentFailed(string contractName);
    error DeploymentInProgress();
    error DeploymentNotInProgress();
    error DeploymentAlreadyCompleted();
    error InsufficientGas();
    
    // Access control errors
    error UnauthorizedAccess();
    error InvalidAddress();
    error ReentrantCall();
    
    // State errors
    error InvalidState();
    error StateTransitionFailed();
    error ContractAlreadyDeployed(string name);
    
    // Rollback errors
    error RollbackFailed();
    error NoDeploymentToRollback();
    error RollbackInProgress();
    
    // Registry errors
    error AddressNotSet(string name);
    error RegistryFull();
    error InvalidRegistryOperation();
    
    // General errors
    error InvalidInput();
    error OperationFailed();
    error ContractSizeTooLarge();
    error InvalidConstructorArgs();
}