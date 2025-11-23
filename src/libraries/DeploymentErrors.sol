// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

library DeploymentErrors {
    // Access control errors
    error Unauthorized(address caller);
    
    // Contract management errors
    error InvalidContractId();
    error ContractAlreadyExists(bytes32 contractId);
    error ContractNotFound(bytes32 contractId);
    error EmptyBytecode();
    
    // Dependency errors
    error CircularDependency(bytes32 contractId);
    error DependencyNotFound(bytes32 dependency);
    error DependencyNotDeployed(bytes32 dependency);
    error InvalidDependencyList();
    
    // Deployment state errors
    error DeploymentInProgress();
    error NoDeploymentInProgress();
    error NoContractsToDeployment();
    error DeploymentFailed(bytes32 contractId);
    error DeploymentAlreadyCompleted();
    
    // Address injection errors
    error AddressInjectionFailed(bytes32 contractId);
    error AddressInjectionTimeout(bytes32 contractId);
    error PlaceholderNotFound(bytes32 placeholder);
    
    // Rollback errors
    error RollbackFailed();
    error RollbackNotAvailable();
    error InvalidRollbackState();
    
    // Registry errors
    error AddressNotRegistered(bytes32 contractId);
    error AddressAlreadyRegistered(bytes32 contractId);
    error InvalidAddress();
    
    // General errors
    error InvalidInput();
    error OperationNotPermitted();
    error InsufficientGas();
    error NoContractsToDeployment();
}