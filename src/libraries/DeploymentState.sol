// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../interfaces/IDeploymentState.sol";
import "./DeploymentErrors.sol";

/**
 * @title DeploymentState
 * @notice Library for managing deployment state and tracking progress
 */
library DeploymentState {
    using DeploymentErrors for *;

    /**
     * @notice Storage structure for deployment state
     */
    struct Storage {
        mapping(bytes32 => IDeploymentState.DeploymentInfo) deployments;
        mapping(IDeploymentState.DeploymentStatus => bytes32[]) deploymentsByStatus;
        mapping(bytes32 => uint256) deploymentStatusIndex;
        bytes32[] allDeployments;
        uint256 deploymentCounter;
    }

    /**
     * @notice Register a new deployment
     * @param self Storage reference
     * @param contractName Name of the contract to deploy
     * @param dependencies List of contract dependencies
     * @return deploymentId Unique identifier for the deployment
     */
    function registerDeployment(
        Storage storage self,
        string memory contractName,
        string[] memory dependencies
    ) internal returns (bytes32 deploymentId) {
        if (bytes(contractName).length == 0) {
            revert DeploymentErrors.InvalidContractName();
        }

        self.deploymentCounter++;
        deploymentId = keccak256(
            abi.encodePacked(
                contractName,
                block.timestamp,
                self.deploymentCounter
            )
        );

        IDeploymentState.DeploymentInfo storage deployment = self.deployments[deploymentId];
        deployment.contractName = contractName;
        deployment.deploymentId = deploymentId;
        deployment.status = IDeploymentState.DeploymentStatus.PENDING;
        deployment.timestamp = block.timestamp;
        deployment.dependencies = dependencies;

        self.allDeployments.push(deploymentId);
        self.deploymentsByStatus[IDeploymentState.DeploymentStatus.PENDING].push(deploymentId);
        self.deploymentStatusIndex[deploymentId] = 
            self.deploymentsByStatus[IDeploymentState.DeploymentStatus.PENDING].length - 1;

        return deploymentId;
    }

    /**
     * @notice Update deployment status
     * @param self Storage reference
     * @param deploymentId Unique deployment identifier
     * @param status New deployment status
     * @param contractAddress Deployed contract address (if successful)
     * @param errorData Error information (if failed)
     */
    function updateDeploymentStatus(
        Storage storage self,
        bytes32 deploymentId,
        IDeploymentState.DeploymentStatus status,
        address contractAddress,
        bytes memory errorData
    ) internal {
        IDeploymentState.DeploymentInfo storage deployment = self.deployments[deploymentId];
        
        if (deployment.deploymentId == bytes32(0)) {
            revert DeploymentErrors.DeploymentNotFound(deploymentId);
        }

        IDeploymentState.DeploymentStatus oldStatus = deployment.status;
        
        // Remove from old status array
        _removeFromStatusArray(self, deploymentId, oldStatus);
        
        // Update deployment info
        deployment.status = status;
        deployment.contractAddress = contractAddress;
        deployment.errorData = errorData;
        deployment.timestamp = block.timestamp;
        
        // Add to new status array
        self.deploymentsByStatus[status].push(deploymentId);
        self.deploymentStatusIndex[deploymentId] = 
            self.deploymentsByStatus[status].length - 1;
    }

    /**
     * @notice Get deployment information
     * @param self Storage reference
     * @param deploymentId Unique deployment identifier
     * @return deployment Deployment information
     */
    function getDeployment(
        Storage storage self,
        bytes32 deploymentId
    ) internal view returns (IDeploymentState.DeploymentInfo memory deployment) {
        deployment = self.deployments[deploymentId];
        
        if (deployment.deploymentId == bytes32(0)) {
            revert DeploymentErrors.DeploymentNotFound(deploymentId);
        }
    }

    /**
     * @notice Get deployments by status
     * @param self Storage reference
     * @param status Deployment status to filter by
     * @return deploymentIds Array of deployment identifiers
     */
    function getDeploymentsByStatus(
        Storage storage self,
        IDeploymentState.DeploymentStatus status
    ) internal view returns (bytes32[] memory deploymentIds) {
        return self.deploymentsByStatus[status];
    }

    /**
     * @notice Get deployment progress summary
     * @param self Storage reference
     * @return pending Number of pending deployments
     * @return inProgress Number of in-progress deployments
     * @return completed Number of completed deployments
     * @return failed Number of failed deployments
     * @return rolledBack Number of rolled back deployments
     */
    function getDeploymentProgress(
        Storage storage self
    ) internal view returns (
        uint256 pending,
        uint256 inProgress,
        uint256 completed,
        uint256 failed,
        uint256 rolledBack
    ) {
        pending = self.deploymentsByStatus[IDeploymentState.DeploymentStatus.PENDING].length;
        inProgress = self.deploymentsByStatus[IDeploymentState.DeploymentStatus.IN_PROGRESS].length;
        completed = self.deploymentsByStatus[IDeploymentState.DeploymentStatus.COMPLETED].length;
        failed = self.deploymentsByStatus[IDeploymentState.DeploymentStatus.FAILED].length;
        rolledBack = self.deploymentsByStatus[IDeploymentState.DeploymentStatus.ROLLED_BACK].length;
    }

    /**
     * @notice Remove deployment from status array
     * @param self Storage reference
     * @param deploymentId Deployment to remove
     * @param status Status array to remove from
     */
    function _removeFromStatusArray(
        Storage storage self,
        bytes32 deploymentId,
        IDeploymentState.DeploymentStatus status
    ) private {
        bytes32[] storage statusArray = self.deploymentsByStatus[status];
        uint256 index = self.deploymentStatusIndex[deploymentId];
        uint256 lastIndex = statusArray.length - 1;
        
        if (index != lastIndex) {
            bytes32 lastDeploymentId = statusArray[lastIndex];
            statusArray[index] = lastDeploymentId;
            self.deploymentStatusIndex[lastDeploymentId] = index;
        }
        
        statusArray.pop();
        delete self.deploymentStatusIndex[deploymentId];
    }
}