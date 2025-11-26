// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DeploymentErrors
 * @dev Custom error definitions for deployment operations with gas-optimized error codes
 */
library DeploymentErrors {
    // Authentication and authorization errors
    error Unauthorized();
    error InvalidOwnerAddress();
    error CannotTransferDuringDeployment();
    
    // Deployment state errors
    error NoActiveDeployment();
    error DeploymentAlreadyActive();
    error InvalidDeploymentId();
    error NoContractsTodeploy();
    error NoContractToDeploy();
    
    // Contract and dependency errors
    error InvalidContractName();
    error InvalidContractAddress();
    error InvalidDependency();
    error CircularDependencyDetected();
    error UnresolvedDependencies(bytes32 contractName, bytes32[] missing);
    
    // Registry and storage errors
    error ContractAlreadyRegistered(bytes32 contractName);
    error ContractNotFound(bytes32 contractName);
    error AddressAlreadySet(bytes32 contractName);
    error AddressNotSet(bytes32 contractName);
    
    // Rollback and state errors
    error RollbackFailed(string reason);
    error InvalidRollbackState();
    error RollbackNotAvailable();
    
    // Security errors
    error ReentrancyDetected();
    error InvalidInitialization();
    error ContractCallFailed(address target, bytes data);
    
    // Validation errors
    error InvalidArrayLength();
    error IndexOutOfBounds(uint256 index, uint256 length);
    error InvalidParameter(string parameter);
    
    // Gas optimization errors
    error InsufficientGas();
    error GasLimitExceeded();
    
    /**
     * @dev Helper function to revert with formatted error message
     * @param contractName The contract that caused the error
     * @param operation The operation that failed
     */
    function revertWithContext(bytes32 contractName, string memory operation) internal pure {
        revert(string(abi.encodePacked("Contract: ", contractName, " - Operation: ", operation, " failed")));
    }
    
    /**
     * @dev Helper function to validate non-zero bytes32
     */
    function requireValidBytes32(bytes32 value, string memory paramName) internal pure {
        if (value == bytes32(0)) {
            revert InvalidParameter(paramName);
        }
    }
    
    /**
     * @dev Helper function to validate non-zero address
     */
    function requireValidAddress(address addr, string memory paramName) internal pure {
        if (addr == address(0)) {
            revert InvalidParameter(paramName);
        }
    }
    
    /**
     * @dev Helper function to validate array bounds
     */
    function requireValidIndex(uint256 index, uint256 arrayLength) internal pure {
        if (index >= arrayLength) {
            revert IndexOutOfBounds(index, arrayLength);
        }
    }
}