// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Library containing all error messages for the deployment orchestrator
 */
library DeploymentErrors {
    // Orchestrator errors
    string internal constant DEPLOYMENT_FAILED = "Deployment failed";
    string internal constant INVALID_DEPLOYMENT_DATA = "Invalid deployment data";
    string internal constant DEPLOYMENT_IN_PROGRESS = "Deployment already in progress";
    string internal constant NO_DEPLOYMENT_IN_PROGRESS = "No deployment in progress";
    string internal constant UNAUTHORIZED_CALLER = "Unauthorized caller";
    string internal constant DEPLOYMENT_ALREADY_COMPLETED = "Deployment already completed";
    string internal constant ROLLBACK_FAILED = "Rollback operation failed";
    string internal constant INVALID_CONTRACT_INDEX = "Invalid contract index";
    
    // Dependency resolver errors
    string internal constant CIRCULAR_DEPENDENCY = "Circular dependency detected";
    string internal constant INVALID_DEPENDENCY = "Invalid dependency";
    string internal constant DEPENDENCY_NOT_FOUND = "Dependency not found";
    string internal constant ALREADY_INITIALIZED = "Graph already initialized";
    string internal constant NOT_INITIALIZED = "Graph not initialized";
    string internal constant CONTRACT_NOT_FOUND = "Contract not found in graph";
    string internal constant EMPTY_CONTRACT_NAME = "Contract name cannot be empty";
    string internal constant DUPLICATE_CONTRACT = "Contract already exists";
    
    // Address registry errors
    string internal constant ADDRESS_ZERO = "Address cannot be zero";
    string internal constant ADDRESS_ALREADY_REGISTERED = "Address already registered";
    string internal constant ADDRESS_NOT_REGISTERED = "Address not registered";
    string internal constant REGISTRY_LOCKED = "Registry is locked";
    string internal constant INVALID_REGISTRY_STATE = "Invalid registry state";
    string internal constant BATCH_OPERATION_FAILED = "Batch operation failed";
    
    // General errors
    string internal constant INVALID_INPUT = "Invalid input parameters";
    string internal constant OPERATION_NOT_ALLOWED = "Operation not allowed";
    string internal constant INSUFFICIENT_GAS = "Insufficient gas for operation";
    string internal constant CONTRACT_SIZE_EXCEEDED = "Contract size limit exceeded";
}