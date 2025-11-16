// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title IDeploymentState
 * @notice Interface for managing deployment state and tracking progress
 */
interface IDeploymentState {
    /**
     * @notice Deployment status enumeration
     */
    enum DeploymentStatus {
        PENDING,
        IN_PROGRESS,
        COMPLETED,
        FAILED,
        ROLLED_BACK
    }

    /**
     * @notice Deployment information structure
     */
    struct DeploymentInfo {
        string contractName;
        bytes32 deploymentId;
        address contractAddress;
        DeploymentStatus status;
        uint256 timestamp;
        string[] dependencies;
        bytes errorData;
    }

    /**
     * @notice Emitted when deployment status changes
     */
    event DeploymentStatusChanged(
        bytes32 indexed deploymentId,
        string indexed contractName,
        DeploymentStatus oldStatus,
        DeploymentStatus newStatus
    );

    /**
     * @notice Emitted when a new deployment is registered
     */
    event DeploymentRegistered(
        bytes32 indexed deploymentId,
        string indexed contractName,
        string[] dependencies
    );

    /**
     * @notice Register a new deployment
     * @param contractName Name of the contract to deploy
     * @param dependencies List of contract dependencies
     * @return deploymentId Unique identifier for the deployment
     */
    function registerDeployment(
        string memory contractName,
        string[] memory dependencies
    ) external returns (bytes32 deploymentId);

    /**
     * @notice Update deployment status
     * @param deploymentId Unique deployment identifier
     * @param status New deployment status
     * @param contractAddress Deployed contract address (if successful)
     * @param errorData Error information (if failed)
     */
    function updateDeploymentStatus(
        bytes32 deploymentId,
        DeploymentStatus status,
        address contractAddress,
        bytes memory errorData
    ) external;

    /**
     * @notice Get deployment information
     * @param deploymentId Unique deployment identifier
     * @return deployment Deployment information
     */
    function getDeployment(bytes32 deploymentId)
        external
        view
        returns (DeploymentInfo memory deployment);

    /**
     * @notice Get deployment status
     * @param deploymentId Unique deployment identifier
     * @return status Current deployment status
     */
    function getDeploymentStatus(bytes32 deploymentId)
        external
        view
        returns (DeploymentStatus status);

    /**
     * @notice Get all deployments with a specific status
     * @param status Deployment status to filter by
     * @return deploymentIds Array of deployment identifiers
     */
    function getDeploymentsByStatus(DeploymentStatus status)
        external
        view
        returns (bytes32[] memory deploymentIds);

    /**
     * @notice Get deployment progress summary
     * @return pending Number of pending deployments
     * @return inProgress Number of in-progress deployments
     * @return completed Number of completed deployments
     * @return failed Number of failed deployments
     * @return rolledBack Number of rolled back deployments
     */
    function getDeploymentProgress()
        external
        view
        returns (
            uint256 pending,
            uint256 inProgress,
            uint256 completed,
            uint256 failed,
            uint256 rolledBack
        );
}