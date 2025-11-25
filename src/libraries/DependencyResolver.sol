// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../interfaces/IDependencyResolver.sol";
import "./DeploymentErrors.sol";

/**
 * @title DependencyResolver
 * @dev Library for resolving deployment dependencies using optimized topological sorting
 */
library DependencyResolver {
    using DependencyResolver for DependencyGraph;

    struct DependencyGraph {
        mapping(string => string[]) dependencies;
        mapping(string => uint256) inDegree;
        mapping(string => bool) registered;
        string[] contracts;
        uint256 contractCount;
    }

    /**
     * @dev Add a contract to the dependency graph
     * @param graph The dependency graph
     * @param contractName Name of the contract
     */
    function addContract(
        DependencyGraph storage graph,
        string memory contractName
    ) internal {
        if (graph.registered[contractName]) {
            revert DeploymentErrors.DuplicateContract(contractName);
        }
        
        graph.contracts.push(contractName);
        graph.registered[contractName] = true;
        graph.contractCount++;
    }

    /**
     * @dev Add a dependency relationship between contracts
     * @param graph The dependency graph
     * @param contractName The contract that depends on another
     * @param dependency The contract that contractName depends on
     */
    function addDependency(
        DependencyGraph storage graph,
        string memory contractName,
        string memory dependency
    ) internal {
        if (!graph.registered[contractName] || !graph.registered[dependency]) {
            revert DeploymentErrors.ContractNotRegistered();
        }
        
        // Check for self-dependency
        if (keccak256(bytes(contractName)) == keccak256(bytes(dependency))) {
            revert DeploymentErrors.SelfDependency(contractName);
        }
        
        graph.dependencies[contractName].push(dependency);
        graph.inDegree[dependency]++;
    }

    /**
     * @dev Resolve deployment order using optimized Kahn's algorithm
     * @param graph The dependency graph
     * @return deploymentOrder Array of contract names in deployment order
     */
    function resolveDeploymentOrder(
        DependencyGraph storage graph
    ) internal view returns (string[] memory deploymentOrder) {
        if (graph.contractCount == 0) {
            return new string[](0);
        }

        // Create working copies for the algorithm
        mapping(string => uint256) workingInDegree;
        string[] memory queue = new string[](graph.contractCount);
        uint256 queueStart = 0;
        uint256 queueEnd = 0;
        uint256 processedCount = 0;
        
        deploymentOrder = new string[](graph.contractCount);
        
        // Initialize working in-degrees and find initial nodes with no dependencies
        for (uint256 i = 0; i < graph.contracts.length; i++) {
            string memory contractName = graph.contracts[i];
            workingInDegree[contractName] = graph.inDegree[contractName];
            
            if (workingInDegree[contractName] == 0) {
                queue[queueEnd++] = contractName;
            }
        }
        
        // Process queue using Kahn's algorithm
        while (queueStart < queueEnd) {
            string memory current = queue[queueStart++];
            deploymentOrder[processedCount++] = current;
            
            // Reduce in-degree for all dependents
            string[] memory deps = graph.dependencies[current];
            for (uint256 i = 0; i < deps.length; i++) {
                workingInDegree[deps[i]]--;
                if (workingInDegree[deps[i]] == 0) {
                    queue[queueEnd++] = deps[i];
                }
            }
        }
        
        // Check for circular dependencies
        if (processedCount != graph.contractCount) {
            revert DeploymentErrors.CircularDependency();
        }
        
        return deploymentOrder;
    }

    /**
     * @dev Get all dependencies for a specific contract
     * @param graph The dependency graph
     * @param contractName Name of the contract
     * @return dependencies Array of dependency names
     */
    function getDependencies(
        DependencyGraph storage graph,
        string memory contractName
    ) internal view returns (string[] memory dependencies) {
        if (!graph.registered[contractName]) {
            revert DeploymentErrors.ContractNotRegistered();
        }
        return graph.dependencies[contractName];
    }

    /**
     * @dev Check if a contract has any dependencies
     * @param graph The dependency graph
     * @param contractName Name of the contract
     * @return hasDeps True if contract has dependencies
     */
    function hasDependencies(
        DependencyGraph storage graph,
        string memory contractName
    ) internal view returns (bool hasDeps) {
        if (!graph.registered[contractName]) {
            return false;
        }
        return graph.dependencies[contractName].length > 0;
    }

    /**
     * @dev Validate the entire dependency graph for consistency
     * @param graph The dependency graph
     * @return isValid True if graph is valid
     */
    function validateGraph(
        DependencyGraph storage graph
    ) internal view returns (bool isValid) {
        // Try to resolve deployment order - will revert if circular dependencies exist
        try this.resolveDeploymentOrder(graph) {
            return true;
        } catch {
            return false;
        }
    }

    /**
     * @dev Get the number of contracts in the graph
     * @param graph The dependency graph
     * @return count Number of registered contracts
     */
    function getContractCount(
        DependencyGraph storage graph
    ) internal view returns (uint256 count) {
        return graph.contractCount;
    }

    /**
     * @dev Clear all data from the dependency graph
     * @param graph The dependency graph
     */
    function clear(DependencyGraph storage graph) internal {
        for (uint256 i = 0; i < graph.contracts.length; i++) {
            string memory contractName = graph.contracts[i];
            delete graph.dependencies[contractName];
            delete graph.inDegree[contractName];
            delete graph.registered[contractName];
        }
        delete graph.contracts;
        graph.contractCount = 0;
    }
}