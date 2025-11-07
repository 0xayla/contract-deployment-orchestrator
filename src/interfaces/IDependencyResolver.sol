// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title IDependencyResolver
 * @dev Interface for dependency graph resolution and ordering
 */
interface IDependencyResolver {
    struct DependencyNode {
        string contractName;
        string[] dependencies;
        uint256 deploymentOrder;
        bool isResolved;
    }

    event DependencyGraphResolved(string indexed batchId, string[] orderedContracts);
    event CircularDependencyDetected(string indexed batchId, string[] cyclePath);

    function resolveDependencyOrder(string memory batchId, string[] memory contractNames, string[][] memory dependencies) 
        external returns (string[] memory orderedContracts);
    
    function validateDependencyGraph(string[] memory contractNames, string[][] memory dependencies) 
        external pure returns (bool isValid, string[] memory cyclePath);
    
    function getDependencyOrder(string memory batchId) external view returns (string[] memory);
}