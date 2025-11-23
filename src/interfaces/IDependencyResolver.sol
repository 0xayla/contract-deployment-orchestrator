// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title IDependencyResolver
 * @notice Interface for dependency resolution functionality
 * @dev Provides methods for resolving deployment order and validating dependency graphs
 */
interface IDependencyResolver {
    /**
     * @notice Emitted when dependency resolution is completed
     * @param totalContracts Number of contracts in the dependency graph
     * @param resolutionTime Gas used for resolution (approximate)
     */
    event DependencyResolved(uint256 indexed totalContracts, uint256 resolutionTime);

    /**
     * @notice Emitted when a circular dependency is detected
     * @param contractIds Array of contract IDs involved in the cycle
     */
    event CircularDependencyDetected(uint256[] contractIds);

    /**
     * @notice Resolves deployment order based on dependencies
     * @param dependencies Array of [dependent, dependency] pairs
     * @return orderedIds Deployment order with dependencies resolved
     * @dev Should revert if circular dependencies are detected
     */
    function resolveDependencies(uint256[2][] calldata dependencies)
        external
        pure
        returns (uint256[] memory orderedIds);

    /**
     * @notice Validates dependency graph for cycles
     * @param dependencies Array of dependency pairs to validate
     * @return isValid True if no cycles exist
     */
    function validateNoCycles(uint256[2][] calldata dependencies)
        external
        pure
        returns (bool isValid);

    /**
     * @notice Gets direct dependencies for a contract
     * @param contractId Target contract identifier
     * @param dependencies Full dependency graph
     * @return deps Array of direct dependency IDs
     */
    function getDirectDependencies(
        uint256 contractId,
        uint256[2][] calldata dependencies
    ) external pure returns (uint256[] memory deps);

    /**
     * @notice Calculates deployment depth for a contract
     * @param contractId Target contract identifier
     * @param dependencies Full dependency graph
     * @return depth Maximum depth in dependency chain
     */
    function getDeploymentDepth(
        uint256 contractId,
        uint256[2][] calldata dependencies
    ) external pure returns (uint256 depth);

    /**
     * @notice Gets contracts that depend on a specific contract
     * @param contractId Target contract identifier
     * @param dependencies Full dependency graph
     * @return dependents Array of dependent contract IDs
     */
    function getDependents(
        uint256 contractId,
        uint256[2][] calldata dependencies
    ) external pure returns (uint256[] memory dependents);
}