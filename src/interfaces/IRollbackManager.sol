// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title IRollbackManager
 * @dev Interface for managing deployment rollbacks
 */
interface IRollbackManager {
    /**
     * @dev Emitted when a deployment checkpoint is created
     * @param checkpointId Unique identifier for the checkpoint
     * @param contractCount Number of contracts deployed at this checkpoint
     */
    event CheckpointCreated(bytes32 indexed checkpointId, uint256 contractCount);

    /**
     * @dev Emitted when a rollback is initiated
     * @param checkpointId The checkpoint to rollback to
     * @param contractsDestroyed Number of contracts destroyed during rollback
     */
    event RollbackInitiated(bytes32 indexed checkpointId, uint256 contractsDestroyed);

    /**
     * @dev Emitted when rollback is completed
     * @param checkpointId The checkpoint that was rolled back to
     * @param success Whether the rollback was successful
     */
    event RollbackCompleted(bytes32 indexed checkpointId, bool success);

    /**
     * @dev Creates a checkpoint of the current deployment state
     * @return checkpointId Unique identifier for the created checkpoint
     */
    function createCheckpoint() external returns (bytes32 checkpointId);

    /**
     * @dev Rolls back deployment to a specific checkpoint
     * @param checkpointId The checkpoint to rollback to
     * @return success Whether the rollback was successful
     */
    function rollbackToCheckpoint(bytes32 checkpointId) external returns (bool success);

    /**
     * @dev Gets the current checkpoint ID
     * @return checkpointId The current checkpoint identifier
     */
    function getCurrentCheckpoint() external view returns (bytes32 checkpointId);

    /**
     * @dev Checks if a checkpoint exists
     * @param checkpointId The checkpoint to check
     * @return exists Whether the checkpoint exists
     */
    function checkpointExists(bytes32 checkpointId) external view returns (bool exists);

    /**
     * @dev Gets the number of contracts deployed at a checkpoint
     * @param checkpointId The checkpoint to query
     * @return count Number of contracts at the checkpoint
     */
    function getCheckpointContractCount(bytes32 checkpointId) external view returns (uint256 count);
}