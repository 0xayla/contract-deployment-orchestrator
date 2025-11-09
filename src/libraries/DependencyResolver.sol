// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../interfaces/IDependencyResolver.sol";
import "./DeploymentErrors.sol";

/**
 * @title DependencyResolver
 * @dev Library for resolving deployment order based on contract dependencies
 */
library DependencyResolver {
    /**
     * @dev Represents a contract in the dependency graph
     */
    struct ContractNode {
        string name;
        address deployedAddress;
        string[] dependencies;
        bool visited;
        bool inStack;
        bool deployed;
    }

    /**
     * @dev Dependency graph state
     */
    struct DependencyGraph {
        mapping(string => ContractNode) nodes;
        string[] contractNames;
        mapping(string => uint256) nameToIndex;
        bool initialized;
    }

    /**
     * @dev Initialize the dependency graph with contract definitions
     * @param graph The dependency graph storage
     * @param contractNames Array of contract names
     * @param dependencies Array of dependency arrays for each contract
     */
    function initializeGraph(
        DependencyGraph storage graph,
        string[] memory contractNames,
        string[][] memory dependencies
    ) internal {
        if (contractNames.length != dependencies.length) {
            revert DeploymentErrors.InvalidDependencyConfiguration();
        }

        // Clear existing data
        for (uint256 i = 0; i < graph.contractNames.length; i++) {
            delete graph.nodes[graph.contractNames[i]];
            delete graph.nameToIndex[graph.contractNames[i]];
        }
        delete graph.contractNames;

        // Initialize nodes
        for (uint256 i = 0; i < contractNames.length; i++) {
            string memory contractName = contractNames[i];
            
            graph.nodes[contractName] = ContractNode({
                name: contractName,
                deployedAddress: address(0),
                dependencies: dependencies[i],
                visited: false,
                inStack: false,
                deployed: false
            });
            
            graph.contractNames.push(contractName);
            graph.nameToIndex[contractName] = i;
        }

        graph.initialized = true;
    }

    /**
     * @dev Resolve deployment order using topological sort
     * @param graph The dependency graph
     * @return orderedContracts Array of contract names in deployment order
     */
    function resolveDeploymentOrder(
        DependencyGraph storage graph
    ) internal view returns (string[] memory orderedContracts) {
        if (!graph.initialized) {
            revert DeploymentErrors.GraphNotInitialized();
        }

        // Validate all dependencies exist
        _validateDependencies(graph);

        // Perform topological sort with cycle detection
        string[] memory result = new string[](graph.contractNames.length);
        uint256 resultIndex = 0;
        
        // Create temporary visited tracking
        mapping(string => bool) visited;
        mapping(string => bool) inStack;
        
        for (uint256 i = 0; i < graph.contractNames.length; i++) {
            string memory contractName = graph.contractNames[i];
            if (!visited[contractName]) {
                resultIndex = _topologicalSortUtil(
                    graph,
                    contractName,
                    visited,
                    inStack,
                    result,
                    resultIndex
                );
            }
        }

        // Reverse the result array for correct deployment order
        orderedContracts = new string[](graph.contractNames.length);
        for (uint256 i = 0; i < graph.contractNames.length; i++) {
            orderedContracts[i] = result[graph.contractNames.length - 1 - i];
        }

        return orderedContracts;
    }

    /**
     * @dev Mark a contract as deployed and store its address
     * @param graph The dependency graph
     * @param contractName Name of the deployed contract
     * @param deployedAddress Address of the deployed contract
     */
    function markDeployed(
        DependencyGraph storage graph,
        string memory contractName,
        address deployedAddress
    ) internal {
        if (bytes(graph.nodes[contractName].name).length == 0) {
            revert DeploymentErrors.ContractNotFound(contractName);
        }
        
        graph.nodes[contractName].deployedAddress = deployedAddress;
        graph.nodes[contractName].deployed = true;
    }

    /**
     * @dev Get deployed address of a contract
     * @param graph The dependency graph
     * @param contractName Name of the contract
     * @return deployedAddress Address of the deployed contract
     */
    function getDeployedAddress(
        DependencyGraph storage graph,
        string memory contractName
    ) internal view returns (address deployedAddress) {
        ContractNode storage node = graph.nodes[contractName];
        if (bytes(node.name).length == 0) {
            revert DeploymentErrors.ContractNotFound(contractName);
        }
        
        return node.deployedAddress;
    }

    /**
     * @dev Check if all dependencies of a contract are deployed
     * @param graph The dependency graph
     * @param contractName Name of the contract to check
     * @return ready True if all dependencies are deployed
     */
    function areDependenciesReady(
        DependencyGraph storage graph,
        string memory contractName
    ) internal view returns (bool ready) {
        ContractNode storage node = graph.nodes[contractName];
        
        for (uint256 i = 0; i < node.dependencies.length; i++) {
            string memory dependency = node.dependencies[i];
            if (!graph.nodes[dependency].deployed) {
                return false;
            }
        }
        
        return true;
    }

    /**
     * @dev Validate that all dependencies exist in the graph
     * @param graph The dependency graph
     */
    function _validateDependencies(
        DependencyGraph storage graph
    ) private view {
        for (uint256 i = 0; i < graph.contractNames.length; i++) {
            string memory contractName = graph.contractNames[i];
            ContractNode storage node = graph.nodes[contractName];
            
            for (uint256 j = 0; j < node.dependencies.length; j++) {
                string memory dependency = node.dependencies[j];
                if (bytes(graph.nodes[dependency].name).length == 0) {
                    revert DeploymentErrors.DependencyNotFound(contractName, dependency);
                }
            }
        }
    }

    /**
     * @dev Utility function for topological sort with cycle detection
     */
    function _topologicalSortUtil(
        DependencyGraph storage graph,
        string memory contractName,
        mapping(string => bool) storage visited,
        mapping(string => bool) storage inStack,
        string[] memory result,
        uint256 resultIndex
    ) private view returns (uint256 newResultIndex) {
        visited[contractName] = true;
        inStack[contractName] = true;
        
        ContractNode storage node = graph.nodes[contractName];
        
        // Visit all dependencies first
        for (uint256 i = 0; i < node.dependencies.length; i++) {
            string memory dependency = node.dependencies[i];
            
            if (inStack[dependency]) {
                revert DeploymentErrors.CircularDependency(contractName, dependency);
            }
            
            if (!visited[dependency]) {
                resultIndex = _topologicalSortUtil(
                    graph,
                    dependency,
                    visited,
                    inStack,
                    result,
                    resultIndex
                );
            }
        }
        
        inStack[contractName] = false;
        result[resultIndex] = contractName;
        return resultIndex + 1;
    }
}