// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Custom errors for deployment orchestration
 */
library DeploymentErrors {
    /**
     * @dev Thrown when a circular dependency is detected
     */
    error CircularDependency(string contractName);
    
    /**
     * @dev Thrown when a contract dependency is not found
     */
    error DependencyNotFound(string dependency);
    
    /**
     * @dev Thrown when deployment fails
     */
    error DeploymentFailed(string contractName);
    
    /**
     * @dev Thrown when trying to deploy with invalid parameters
     */
    error InvalidDeploymentParameters();
    
    /**
     * @dev Thrown when dependency resolution fails
     */
    error DependencyResolutionFailed();
    
    /**
     * @dev Thrown when contract name is empty
     */
    error EmptyContractName();
    
    /**
     * @dev Thrown when zero address is provided where valid address expected
     */
    error ZeroAddress();
    
    /**
     * @dev Thrown when trying to register a contract that already exists
     */
    error ContractAlreadyExists(string contractName);
    
    /**
     * @dev Thrown when trying to access a contract that doesn't exist
     */
    error ContractNotFound(string contractName);
    
    /**
     * @dev Thrown when unauthorized access is attempted
     */
    error Unauthorized();
    
    /**
     * @dev Thrown when deployment is already in progress
     */
    error DeploymentInProgress();
    
    /**
     * @dev Thrown when no deployment is in progress
     */
    error NoDeploymentInProgress();
}