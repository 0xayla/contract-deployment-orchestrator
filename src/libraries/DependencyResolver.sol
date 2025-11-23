// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../interfaces/IDependencyResolver.sol";
import "./DeploymentErrors.sol";

/**
 * @title DependencyResolver
 * @notice Optimized library for resolving contract deployment dependencies using Kahn's algorithm
 * @dev Uses memory-efficient data structures and iterative approach for better gas usage
 */
library DependencyResolver {
    struct Node {
        uint256 id;
        uint256 inDegree;
        bool visited;
    }

    struct Graph {
        mapping(uint256 => Node) nodes;
        mapping(uint256 => uint256[]) adjacencyList;
        uint256[] nodeIds;
        uint256 nodeCount;
    }

    /**
     * @notice Resolves deployment order using optimized topological sort
     * @param dependencies Array of dependency pairs [dependent, dependency]
     * @return orderedIds Deployment order with dependencies first
     */
    function resolveDependencies(uint256[2][] memory dependencies)
        internal
        pure
        returns (uint256[] memory orderedIds)
    {
        if (dependencies.length == 0) {
            return new uint256[](0);
        }

        Graph memory graph = _buildOptimizedGraph(dependencies);
        return _topologicalSort(graph);
    }

    /**
     * @notice Validates that dependency graph has no cycles
     * @param dependencies Array of dependency pairs to validate
     * @return isValid True if graph is acyclic
     */
    function validateNoCycles(uint256[2][] memory dependencies)
        internal
        pure
        returns (bool isValid)
    {
        if (dependencies.length == 0) return true;
        
        Graph memory graph = _buildOptimizedGraph(dependencies);
        uint256[] memory result = _topologicalSort(graph);
        
        // If topological sort returns fewer nodes than expected, there's a cycle
        return result.length == graph.nodeCount;
    }

    /**
     * @notice Builds an optimized graph structure with pre-calculated in-degrees
     * @param dependencies Array of dependency pairs
     * @return graph Optimized graph structure
     */
    function _buildOptimizedGraph(uint256[2][] memory dependencies)
        private
        pure
        returns (Graph memory graph)
    {
        // First pass: collect unique nodes and count occurrences
        mapping(uint256 => bool) seen;
        uint256[] memory tempNodes = new uint256[](dependencies.length * 2);
        uint256 uniqueCount = 0;

        for (uint256 i = 0; i < dependencies.length; i++) {
            uint256 dependent = dependencies[i][0];
            uint256 dependency = dependencies[i][1];

            if (!seen[dependent]) {
                tempNodes[uniqueCount] = dependent;
                seen[dependent] = true;
                uniqueCount++;
            }
            if (!seen[dependency]) {
                tempNodes[uniqueCount] = dependency;
                seen[dependency] = true;
                uniqueCount++;
            }
        }

        // Resize to actual unique count
        graph.nodeIds = new uint256[](uniqueCount);
        for (uint256 i = 0; i < uniqueCount; i++) {
            graph.nodeIds[i] = tempNodes[i];
            graph.nodes[tempNodes[i]] = Node({
                id: tempNodes[i],
                inDegree: 0,
                visited: false
            });
        }
        graph.nodeCount = uniqueCount;

        // Second pass: build adjacency list and calculate in-degrees
        for (uint256 i = 0; i < dependencies.length; i++) {
            uint256 dependent = dependencies[i][0];
            uint256 dependency = dependencies[i][1];

            // Add edge: dependency -> dependent
            graph.adjacencyList[dependency].push(dependent);
            graph.nodes[dependent].inDegree++;
        }
    }

    /**
     * @notice Performs optimized topological sort using Kahn's algorithm
     * @param graph Input graph structure
     * @return result Topologically sorted node IDs
     */
    function _topologicalSort(Graph memory graph)
        private
        pure
        returns (uint256[] memory result)
    {
        result = new uint256[](graph.nodeCount);
        uint256 resultIndex = 0;

        // Create queue with nodes having zero in-degree
        uint256[] memory queue = new uint256[](graph.nodeCount);
        uint256 queueStart = 0;
        uint256 queueEnd = 0;

        // Initialize queue with zero in-degree nodes
        for (uint256 i = 0; i < graph.nodeCount; i++) {
            uint256 nodeId = graph.nodeIds[i];
            if (graph.nodes[nodeId].inDegree == 0) {
                queue[queueEnd] = nodeId;
                queueEnd++;
            }
        }

        // Process queue
        while (queueStart < queueEnd) {
            uint256 currentNode = queue[queueStart];
            queueStart++;
            
            result[resultIndex] = currentNode;
            resultIndex++;

            // Process all neighbors
            uint256[] memory neighbors = graph.adjacencyList[currentNode];
            for (uint256 i = 0; i < neighbors.length; i++) {
                uint256 neighbor = neighbors[i];
                graph.nodes[neighbor].inDegree--;
                
                if (graph.nodes[neighbor].inDegree == 0) {
                    queue[queueEnd] = neighbor;
                    queueEnd++;
                }
            }
        }

        // Check for cycles
        if (resultIndex != graph.nodeCount) {
            revert DeploymentErrors.CircularDependency();
        }
    }

    /**
     * @notice Gets direct dependencies for a specific node
     * @param nodeId Target node ID
     * @param dependencies All dependency pairs
     * @return deps Array of direct dependencies
     */
    function getDirectDependencies(uint256 nodeId, uint256[2][] memory dependencies)
        internal
        pure
        returns (uint256[] memory deps)
    {
        uint256 count = 0;
        
        // Count direct dependencies
        for (uint256 i = 0; i < dependencies.length; i++) {
            if (dependencies[i][0] == nodeId) {
                count++;
            }
        }
        
        deps = new uint256[](count);
        uint256 index = 0;
        
        // Collect direct dependencies
        for (uint256 i = 0; i < dependencies.length; i++) {
            if (dependencies[i][0] == nodeId) {
                deps[index] = dependencies[i][1];
                index++;
            }
        }
    }
}