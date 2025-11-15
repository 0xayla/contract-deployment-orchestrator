// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../interfaces/IRollbackManager.sol";
import "./DeploymentErrors.sol";

/**
 * @title RollbackManager
 * @dev Library for managing deployment rollbacks and checkpoints
 */
library RollbackManager {
    struct Checkpoint {
        bytes32 id;
        uint256 timestamp;
        uint256 contractCount;
        address[] deployedContracts;
        mapping(address => bytes) contractBytecode;
        bool exists;
    }

    struct RollbackState {
        bytes32 currentCheckpointId;
        mapping(bytes32 => Checkpoint) checkpoints;
        bytes32[] checkpointHistory;
        uint256 checkpointCounter;
    }

    /**
     * @dev Creates a new checkpoint with current deployment state
     * @param state The rollback state storage
     * @param deployedContracts Array of currently deployed contract addresses
     * @return checkpointId The created checkpoint ID
     */
    function createCheckpoint(
        RollbackState storage state,
        address[] memory deployedContracts
    ) internal returns (bytes32 checkpointId) {
        state.checkpointCounter++;
        checkpointId = keccak256(
            abi.encodePacked(
                block.timestamp,
                state.checkpointCounter,
                msg.sender
            )
        );

        Checkpoint storage checkpoint = state.checkpoints[checkpointId];
        checkpoint.id = checkpointId;
        checkpoint.timestamp = block.timestamp;
        checkpoint.contractCount = deployedContracts.length;
        checkpoint.deployedContracts = deployedContracts;
        checkpoint.exists = true;

        // Store bytecode for each contract for potential recreation
        for (uint256 i = 0; i < deployedContracts.length; i++) {
            address contractAddr = deployedContracts[i];
            if (contractAddr != address(0)) {
                bytes memory bytecode = _getContractBytecode(contractAddr);
                checkpoint.contractBytecode[contractAddr] = bytecode;
            }
        }

        state.checkpointHistory.push(checkpointId);
        state.currentCheckpointId = checkpointId;

        return checkpointId;
    }

    /**
     * @dev Rolls back deployment to a specific checkpoint
     * @param state The rollback state storage
     * @param checkpointId The checkpoint to rollback to
     * @param currentContracts Array of currently deployed contracts
     * @return success Whether the rollback was successful
     * @return contractsDestroyed Number of contracts destroyed
     */
    function rollbackToCheckpoint(
        RollbackState storage state,
        bytes32 checkpointId,
        address[] memory currentContracts
    ) internal returns (bool success, uint256 contractsDestroyed) {
        if (!state.checkpoints[checkpointId].exists) {
            revert DeploymentErrors.CheckpointNotFound(checkpointId);
        }

        Checkpoint storage targetCheckpoint = state.checkpoints[checkpointId];
        contractsDestroyed = 0;

        // Destroy contracts that were deployed after the checkpoint
        for (uint256 i = 0; i < currentContracts.length; i++) {
            address contractAddr = currentContracts[i];
            if (!_isContractInCheckpoint(targetCheckpoint, contractAddr)) {
                if (_destroyContract(contractAddr)) {
                    contractsDestroyed++;
                }
            }
        }

        // Update current checkpoint
        state.currentCheckpointId = checkpointId;

        // Remove checkpoints created after the target checkpoint
        _cleanupCheckpointsAfter(state, checkpointId);

        return (true, contractsDestroyed);
    }

    /**
     * @dev Gets the current checkpoint ID
     * @param state The rollback state storage
     * @return checkpointId The current checkpoint ID
     */
    function getCurrentCheckpoint(RollbackState storage state)
        internal
        view
        returns (bytes32 checkpointId)
    {
        return state.currentCheckpointId;
    }

    /**
     * @dev Checks if a checkpoint exists
     * @param state The rollback state storage
     * @param checkpointId The checkpoint to check
     * @return exists Whether the checkpoint exists
     */
    function checkpointExists(RollbackState storage state, bytes32 checkpointId)
        internal
        view
        returns (bool exists)
    {
        return state.checkpoints[checkpointId].exists;
    }

    /**
     * @dev Gets the contract count for a checkpoint
     * @param state The rollback state storage
     * @param checkpointId The checkpoint to query
     * @return count The number of contracts at the checkpoint
     */
    function getCheckpointContractCount(RollbackState storage state, bytes32 checkpointId)
        internal
        view
        returns (uint256 count)
    {
        if (!state.checkpoints[checkpointId].exists) {
            revert DeploymentErrors.CheckpointNotFound(checkpointId);
        }
        return state.checkpoints[checkpointId].contractCount;
    }

    /**
     * @dev Gets the bytecode of a deployed contract
     * @param contractAddr The contract address
     * @return bytecode The contract's bytecode
     */
    function _getContractBytecode(address contractAddr) private view returns (bytes memory bytecode) {
        uint256 size;
        assembly {
            size := extcodesize(contractAddr)
        }
        
        if (size == 0) {
            return new bytes(0);
        }
        
        bytecode = new bytes(size);
        assembly {
            extcodecopy(contractAddr, add(bytecode, 0x20), 0, size)
        }
    }

    /**
     * @dev Checks if a contract address exists in a checkpoint
     * @param checkpoint The checkpoint to search
     * @param contractAddr The contract address to find
     * @return found Whether the contract is in the checkpoint
     */
    function _isContractInCheckpoint(Checkpoint storage checkpoint, address contractAddr)
        private
        view
        returns (bool found)
    {
        for (uint256 i = 0; i < checkpoint.deployedContracts.length; i++) {
            if (checkpoint.deployedContracts[i] == contractAddr) {
                return true;
            }
        }
        return false;
    }

    /**
     * @dev Attempts to destroy a contract (limited by Solidity constraints)
     * @param contractAddr The contract to destroy
     * @return success Whether destruction was successful
     */
    function _destroyContract(address contractAddr) private returns (bool success) {
        // Note: In practice, contract destruction is limited in Solidity
        // This is a placeholder for implementation-specific logic
        // In real scenarios, this might involve calling selfdestruct or marking as inactive
        
        uint256 size;
        assembly {
            size := extcodesize(contractAddr)
        }
        
        // Return true if contract has no code (already destroyed or EOA)
        return size == 0;
    }

    /**
     * @dev Cleans up checkpoints created after a target checkpoint
     * @param state The rollback state storage
     * @param targetCheckpointId The target checkpoint to keep
     */
    function _cleanupCheckpointsAfter(RollbackState storage state, bytes32 targetCheckpointId) private {
        uint256 targetIndex = type(uint256).max;
        
        // Find the index of the target checkpoint
        for (uint256 i = 0; i < state.checkpointHistory.length; i++) {
            if (state.checkpointHistory[i] == targetCheckpointId) {
                targetIndex = i;
                break;
            }
        }
        
        if (targetIndex == type(uint256).max) {
            return; // Target checkpoint not found in history
        }
        
        // Remove checkpoints after the target
        while (state.checkpointHistory.length > targetIndex + 1) {
            bytes32 checkpointToRemove = state.checkpointHistory[state.checkpointHistory.length - 1];
            delete state.checkpoints[checkpointToRemove];
            state.checkpointHistory.pop();
        }
    }
}