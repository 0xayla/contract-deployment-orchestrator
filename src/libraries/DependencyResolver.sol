// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./DeploymentErrors.sol";

/**
 * @title DependencyResolver
 * @dev Library for resolving deployment dependencies and determining order
 */
library DependencyResolver {
    using DeploymentErrors for *;

    struct DependencyGraph {
        mapping(bytes32 => bytes32[]) dependencies;
        mapping(bytes32 => bool) visited;
        mapping(bytes32 => bool) inStack;
        bytes32[] contracts;
        uint256 contractCount;
    }

    struct ResolveContext {
        bytes32[] result;
        uint256 resultIndex;
        bool hasCircular;
    }

    /**
     * @dev Add a contract with its dependencies to the graph
     * @param graph The dependency graph
     * @param contractId Unique identifier for the contract
     * @param deps Array of contract IDs this contract depends on
     */
    function addContract(
        DependencyGraph storage graph,
        bytes32 contractId,
        bytes32[] calldata deps
    ) external {
        if (contractId == bytes32(0)) {
            revert DeploymentErrors.InvalidContractId();
        }

        // Check if contract already exists
        bool exists = false;
        for (uint256 i = 0; i < graph.contractCount;) {
            if (graph.contracts[i] == contractId) {
                exists = true;
                break;
            }
            unchecked { ++i; }
        }

        if (!exists) {
            graph.contracts.push(contractId);
            unchecked { ++graph.contractCount; }
        }

        // Validate dependencies exist or will be added
        uint256 depsLength = deps.length;
        for (uint256 i = 0; i < depsLength;) {
            if (deps[i] == bytes32(0)) {
                revert DeploymentErrors.InvalidDependency();
            }
            if (deps[i] == contractId) {
                revert DeploymentErrors.SelfDependency();
            }
            unchecked { ++i; }
        }

        graph.dependencies[contractId] = deps;
    }

    /**
     * @dev Resolve dependencies and return deployment order
     * @param graph The dependency graph
     * @return order Array of contract IDs in deployment order
     */
    function resolve(DependencyGraph storage graph)
        external
        returns (bytes32[] memory order)
    {
        if (graph.contractCount == 0) {
            return new bytes32[](0);
        }

        ResolveContext memory ctx = ResolveContext({
            result: new bytes32[](graph.contractCount),
            resultIndex: 0,
            hasCircular: false
        });

        // Clear visit tracking
        for (uint256 i = 0; i < graph.contractCount;) {
            bytes32 contractId = graph.contracts[i];
            graph.visited[contractId] = false;
            graph.inStack[contractId] = false;
            unchecked { ++i; }
        }

        // Perform DFS for each unvisited contract
        for (uint256 i = 0; i < graph.contractCount;) {
            bytes32 contractId = graph.contracts[i];
            if (!graph.visited[contractId]) {
                _dfsVisit(graph, contractId, ctx);
                if (ctx.hasCircular) {
                    revert DeploymentErrors.CircularDependency();
                }
            }
            unchecked { ++i; }
        }

        // Reverse the result for correct deployment order
        _reverseArray(ctx.result);
        return ctx.result;
    }

    /**
     * @dev Check if a contract has any dependencies
     * @param graph The dependency graph
     * @param contractId Contract to check
     * @return hasDeps True if contract has dependencies
     */
    function hasDependencies(DependencyGraph storage graph, bytes32 contractId)
        external
        view
        returns (bool hasDeps)
    {
        return graph.dependencies[contractId].length > 0;
    }

    /**
     * @dev Get dependencies for a specific contract
     * @param graph The dependency graph
     * @param contractId Contract to get dependencies for
     * @return deps Array of dependency contract IDs
     */
    function getDependencies(DependencyGraph storage graph, bytes32 contractId)
        external
        view
        returns (bytes32[] memory deps)
    {
        return graph.dependencies[contractId];
    }

    /**
     * @dev Internal DFS visit function for topological sort
     */
    function _dfsVisit(
        DependencyGraph storage graph,
        bytes32 contractId,
        ResolveContext memory ctx
    ) private {
        if (graph.inStack[contractId]) {
            ctx.hasCircular = true;
            return;
        }
        
        if (graph.visited[contractId]) {
            return;
        }

        graph.visited[contractId] = true;
        graph.inStack[contractId] = true;

        bytes32[] memory deps = graph.dependencies[contractId];
        uint256 depsLength = deps.length;
        
        for (uint256 i = 0; i < depsLength;) {
            _dfsVisit(graph, deps[i], ctx);
            if (ctx.hasCircular) return;
            unchecked { ++i; }
        }

        graph.inStack[contractId] = false;
        ctx.result[ctx.resultIndex] = contractId;
        unchecked { ++ctx.resultIndex; }
    }

    /**
     * @dev Reverse array in-place for correct deployment order
     */
    function _reverseArray(bytes32[] memory arr) private pure {
        uint256 length = arr.length;
        if (length <= 1) return;
        
        uint256 halfLength = length / 2;
        unchecked {
            for (uint256 i = 0; i < halfLength; ++i) {
                bytes32 temp = arr[i];
                arr[i] = arr[length - 1 - i];
                arr[length - 1 - i] = temp;
            }
        }
    }
}