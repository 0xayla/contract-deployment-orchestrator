// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./DeploymentErrors.sol";

/**
 * @title DependencyResolver
 * @dev Library for resolving deployment dependencies using topological sorting
 */
library DependencyResolver {
    struct DependencyGraph {
        mapping(string => string[]) dependencies;
        mapping(string => uint256) inDegree;
        string[] contracts;
        bool isInitialized;
    }

    /**
     * @dev Initialize the dependency graph
     * @param graph The dependency graph to initialize
     * @param contractNames Array of contract names
     */
    function initialize(
        DependencyGraph storage graph,
        string[] memory contractNames
    ) internal {
        require(!graph.isInitialized, DeploymentErrors.ALREADY_INITIALIZED);
        
        // Clear existing data if any
        delete graph.contracts;
        
        for (uint256 i = 0; i < contractNames.length; i++) {
            graph.contracts.push(contractNames[i]);
            graph.inDegree[contractNames[i]] = 0;
        }
        
        graph.isInitialized = true;
    }

    /**
     * @dev Add a dependency relationship
     * @param graph The dependency graph
     * @param dependent The contract that depends on another
     * @param dependency The contract that is depended upon
     */
    function addDependency(
        DependencyGraph storage graph,
        string memory dependent,
        string memory dependency
    ) internal {
        require(graph.isInitialized, DeploymentErrors.NOT_INITIALIZED);
        
        // Check if dependency already exists to avoid duplicates
        string[] storage deps = graph.dependencies[dependent];
        for (uint256 i = 0; i < deps.length; i++) {
            if (keccak256(bytes(deps[i])) == keccak256(bytes(dependency))) {
                return; // Dependency already exists
            }
        }
        
        graph.dependencies[dependent].push(dependency);
        graph.inDegree[dependency]++;
    }

    /**
     * @dev Resolve deployment order using Kahn's algorithm
     * @param graph The dependency graph
     * @return deploymentOrder Array of contract names in deployment order
     */
    function resolveDeploymentOrder(
        DependencyGraph storage graph
    ) internal view returns (string[] memory deploymentOrder) {
        require(graph.isInitialized, DeploymentErrors.NOT_INITIALIZED);
        
        uint256 contractCount = graph.contracts.length;
        if (contractCount == 0) {
            return new string[](0);
        }
        
        // Create working copies to avoid modifying storage
        string[] memory queue = new string[](contractCount);
        uint256 queueStart = 0;
        uint256 queueEnd = 0;
        
        // Initialize queue with contracts that have no dependencies
        for (uint256 i = 0; i < contractCount; i++) {
            if (graph.inDegree[graph.contracts[i]] == 0) {
                queue[queueEnd] = graph.contracts[i];
                queueEnd++;
            }
        }
        
        deploymentOrder = new string[](contractCount);
        uint256 orderIndex = 0;
        
        // Create a working copy of inDegree for processing
        mapping(string => uint256) workingInDegree;
        for (uint256 i = 0; i < contractCount; i++) {
            workingInDegree[graph.contracts[i]] = graph.inDegree[graph.contracts[i]];
        }
        
        while (queueStart < queueEnd) {
            string memory current = queue[queueStart];
            queueStart++;
            
            deploymentOrder[orderIndex] = current;
            orderIndex++;
            
            // Process all dependencies of current contract
            string[] storage deps = graph.dependencies[current];
            for (uint256 i = 0; i < deps.length; i++) {
                string memory dep = deps[i];
                workingInDegree[dep]--;
                
                if (workingInDegree[dep] == 0) {
                    queue[queueEnd] = dep;
                    queueEnd++;
                }
            }
        }
        
        // Check for circular dependencies
        if (orderIndex != contractCount) {
            revert(DeploymentErrors.CIRCULAR_DEPENDENCY);
        }
        
        return deploymentOrder;
    }

    /**
     * @dev Check if a contract exists in the graph
     * @param graph The dependency graph
     * @param contractName The contract name to check
     * @return exists True if the contract exists in the graph
     */
    function contractExists(
        DependencyGraph storage graph,
        string memory contractName
    ) internal view returns (bool exists) {
        for (uint256 i = 0; i < graph.contracts.length; i++) {
            if (keccak256(bytes(graph.contracts[i])) == keccak256(bytes(contractName))) {
                return true;
            }
        }
        return false;
    }

    /**
     * @dev Get all dependencies of a contract
     * @param graph The dependency graph
     * @param contractName The contract name
     * @return dependencies Array of dependency names
     */
    function getDependencies(
        DependencyGraph storage graph,
        string memory contractName
    ) internal view returns (string[] memory dependencies) {
        return graph.dependencies[contractName];
    }

    /**
     * @dev Reset the dependency graph
     * @param graph The dependency graph to reset
     */
    function reset(DependencyGraph storage graph) internal {
        for (uint256 i = 0; i < graph.contracts.length; i++) {
            string memory contractName = graph.contracts[i];
            delete graph.dependencies[contractName];
            delete graph.inDegree[contractName];
        }
        delete graph.contracts;
        graph.isInitialized = false;
    }
}