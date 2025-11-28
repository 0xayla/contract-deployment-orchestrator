// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./DeploymentErrors.sol";
import "../interfaces/IDependencyResolver.sol";

/**
 * @title DependencyResolver
 * @dev Library for resolving contract deployment dependencies using topological sort
 */
library DependencyResolver {
    using DependencyResolver for DependencyGraph;

    struct DependencyGraph {
        mapping(bytes32 => ContractNode) nodes;
        mapping(bytes32 => bool) exists;
        bytes32[] contractIds;
        uint256 totalContracts;
    }

    struct ContractNode {
        bytes32 id;
        bytes32[] dependencies;
        bytes32[] dependents;
        uint256 inDegree;
        bool deployed;
    }

    /**
     * @dev Add a contract to the dependency graph
     * @param graph The dependency graph
     * @param contractId Unique identifier for the contract
     * @param dependencies Array of contract IDs this contract depends on
     */
    function addContract(
        DependencyGraph storage graph,
        bytes32 contractId,
        bytes32[] memory dependencies
    ) internal {
        if (graph.exists[contractId]) {
            revert DeploymentErrors.DuplicateContract(contractId);
        }

        graph.nodes[contractId] = ContractNode({
            id: contractId,
            dependencies: dependencies,
            dependents: new bytes32[](0),
            inDegree: dependencies.length,
            deployed: false
        });

        graph.exists[contractId] = true;
        graph.contractIds.push(contractId);
        graph.totalContracts++;

        // Update dependent relationships
        for (uint256 i = 0; i < dependencies.length; i++) {
            if (!graph.exists[dependencies[i]]) {
                revert DeploymentErrors.DependencyNotFound(dependencies[i]);
            }
            graph.nodes[dependencies[i]].dependents.push(contractId);
        }
    }

    /**
     * @dev Remove a contract from the dependency graph
     * @param graph The dependency graph
     * @param contractId Contract to remove
     */
    function removeContract(
        DependencyGraph storage graph,
        bytes32 contractId
    ) internal {
        if (!graph.exists[contractId]) {
            revert DeploymentErrors.ContractNotFound(contractId);
        }

        ContractNode storage node = graph.nodes[contractId];
        
        // Remove from dependents of dependencies
        for (uint256 i = 0; i < node.dependencies.length; i++) {
            _removeDependentFromNode(graph, node.dependencies[i], contractId);
        }

        // Update in-degree of dependents
        for (uint256 i = 0; i < node.dependents.length; i++) {
            graph.nodes[node.dependents[i]].inDegree--;
        }

        delete graph.nodes[contractId];
        graph.exists[contractId] = false;
        graph.totalContracts--;

        // Remove from contractIds array
        for (uint256 i = 0; i < graph.contractIds.length; i++) {
            if (graph.contractIds[i] == contractId) {
                graph.contractIds[i] = graph.contractIds[graph.contractIds.length - 1];
                graph.contractIds.pop();
                break;
            }
        }
    }

    /**
     * @dev Resolve deployment order using topological sort
     * @param graph The dependency graph
     * @return deploymentOrder Array of contract IDs in deployment order
     */
    function resolveDeploymentOrder(
        DependencyGraph storage graph
    ) internal view returns (bytes32[] memory deploymentOrder) {
        if (graph.totalContracts == 0) {
            return new bytes32[](0);
        }

        // Create a copy of in-degrees for processing
        mapping(bytes32 => uint256) tempInDegree;
        bytes32[] memory queue = new bytes32[](graph.totalContracts);
        uint256 queueStart = 0;
        uint256 queueEnd = 0;
        
        // Initialize temp in-degrees and find nodes with no dependencies
        for (uint256 i = 0; i < graph.contractIds.length; i++) {
            bytes32 contractId = graph.contractIds[i];
            tempInDegree[contractId] = graph.nodes[contractId].inDegree;
            
            if (tempInDegree[contractId] == 0) {
                queue[queueEnd++] = contractId;
            }
        }

        deploymentOrder = new bytes32[](graph.totalContracts);
        uint256 orderIndex = 0;

        // Process nodes in topological order
        while (queueStart < queueEnd) {
            bytes32 currentId = queue[queueStart++];
            deploymentOrder[orderIndex++] = currentId;

            ContractNode storage currentNode = graph.nodes[currentId];
            
            // Process all dependents
            for (uint256 i = 0; i < currentNode.dependents.length; i++) {
                bytes32 dependentId = currentNode.dependents[i];
                tempInDegree[dependentId]--;
                
                if (tempInDegree[dependentId] == 0) {
                    queue[queueEnd++] = dependentId;
                }
            }
        }

        // Check for circular dependencies
        if (orderIndex != graph.totalContracts) {
            revert DeploymentErrors.CircularDependency();
        }
    }

    /**
     * @dev Check if deployment order is valid
     * @param graph The dependency graph
     * @param deploymentOrder Proposed deployment order
     * @return valid True if order is valid
     */
    function validateDeploymentOrder(
        DependencyGraph storage graph,
        bytes32[] memory deploymentOrder
    ) internal view returns (bool valid) {
        if (deploymentOrder.length != graph.totalContracts) {
            return false;
        }

        mapping(bytes32 => uint256) positions;
        
        // Map contract positions
        for (uint256 i = 0; i < deploymentOrder.length; i++) {
            if (!graph.exists[deploymentOrder[i]]) {
                return false;
            }
            positions[deploymentOrder[i]] = i;
        }

        // Validate dependencies come before dependents
        for (uint256 i = 0; i < deploymentOrder.length; i++) {
            bytes32 contractId = deploymentOrder[i];
            ContractNode storage node = graph.nodes[contractId];
            
            for (uint256 j = 0; j < node.dependencies.length; j++) {
                if (positions[node.dependencies[j]] >= i) {
                    return false;
                }
            }
        }

        return true;
    }

    /**
     * @dev Mark contract as deployed
     * @param graph The dependency graph
     * @param contractId Contract that was deployed
     */
    function markDeployed(
        DependencyGraph storage graph,
        bytes32 contractId
    ) internal {
        if (!graph.exists[contractId]) {
            revert DeploymentErrors.ContractNotFound(contractId);
        }
        graph.nodes[contractId].deployed = true;
    }

    /**
     * @dev Check if contract is deployed
     * @param graph The dependency graph
     * @param contractId Contract to check
     * @return deployed True if contract is deployed
     */
    function isDeployed(
        DependencyGraph storage graph,
        bytes32 contractId
    ) internal view returns (bool deployed) {
        if (!graph.exists[contractId]) {
            revert DeploymentErrors.ContractNotFound(contractId);
        }
        return graph.nodes[contractId].deployed;
    }

    /**
     * @dev Get contract dependencies
     * @param graph The dependency graph
     * @param contractId Contract to query
     * @return dependencies Array of dependency IDs
     */
    function getDependencies(
        DependencyGraph storage graph,
        bytes32 contractId
    ) internal view returns (bytes32[] memory dependencies) {
        if (!graph.exists[contractId]) {
            revert DeploymentErrors.ContractNotFound(contractId);
        }
        return graph.nodes[contractId].dependencies;
    }

    /**
     * @dev Get contract dependents
     * @param graph The dependency graph
     * @param contractId Contract to query
     * @return dependents Array of dependent IDs
     */
    function getDependents(
        DependencyGraph storage graph,
        bytes32 contractId
    ) internal view returns (bytes32[] memory dependents) {
        if (!graph.exists[contractId]) {
            revert DeploymentErrors.ContractNotFound(contractId);
        }
        return graph.nodes[contractId].dependents;
    }

    /**
     * @dev Remove dependent from a node's dependents array
     * @param graph The dependency graph
     * @param nodeId Node to modify
     * @param dependentId Dependent to remove
     */
    function _removeDependentFromNode(
        DependencyGraph storage graph,
        bytes32 nodeId,
        bytes32 dependentId
    ) private {
        bytes32[] storage dependents = graph.nodes[nodeId].dependents;
        
        for (uint256 i = 0; i < dependents.length; i++) {
            if (dependents[i] == dependentId) {
                dependents[i] = dependents[dependents.length - 1];
                dependents.pop();
                break;
            }
        }
    }
}