// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Library containing custom errors for the deployment orchestrator
 */
library DeploymentErrors {
    error BatchAlreadyExists(string batchId);
    error BatchNotFound(string batchId);
    error BatchAlreadyExecuted(string batchId);
    error BatchNotExecuted(string batchId);
    error ContractNotFound(string contractName);
    error ContractAlreadyDeployed(string contractName);
    error DependencyNotResolved(string contractName, string dependency);
    error CircularDependencyDetected(string[] cyclePath);
    error DeploymentFailed(string contractName, string reason);
    error InvalidBytecode(string contractName);
    error InvalidConstructorArgs(string contractName);
    error UnauthorizedAccess(address caller);
    error RollbackFailed(string contractName, string reason);
    error EmptyBatch(string batchId);
    error InvalidDependencyGraph();
}

/**
 * @title DeploymentConstants
 * @dev Library containing constants used throughout the deployment system
 */
library DeploymentConstants {
    uint256 internal constant MAX_CONTRACTS_PER_BATCH = 50;
    uint256 internal constant MAX_DEPENDENCIES_PER_CONTRACT = 10;
    uint256 internal constant MAX_BATCH_ID_LENGTH = 32;
    uint256 internal constant MAX_CONTRACT_NAME_LENGTH = 64;
    bytes32 internal constant DEPLOYMENT_ROLE = keccak256("DEPLOYMENT_ROLE");
    bytes32 internal constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
}