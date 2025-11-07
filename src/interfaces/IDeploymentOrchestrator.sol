// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title IDeploymentOrchestrator
 * @dev Interface for the main deployment orchestrator contract
 */
interface IDeploymentOrchestrator {
    struct DeploymentSpec {
        string contractName;
        bytes bytecode;
        bytes constructorArgs;
        string[] dependencies;
        bool isDeployed;
        address deployedAddress;
    }

    struct DeploymentBatch {
        string batchId;
        DeploymentSpec[] contracts;
        bool isExecuted;
        bool isRolledBack;
    }

    event ContractDeployed(string indexed contractName, address indexed contractAddress, string indexed batchId);
    event BatchExecuted(string indexed batchId, uint256 contractCount);
    event BatchRolledBack(string indexed batchId, string reason);
    event DependencyResolved(string indexed contractName, string indexed dependency, address dependencyAddress);

    function createDeploymentBatch(string memory batchId, DeploymentSpec[] memory specs) external returns (bool);
    function executeDeploymentBatch(string memory batchId) external returns (bool);
    function rollbackDeploymentBatch(string memory batchId, string memory reason) external returns (bool);
    function getDeploymentBatch(string memory batchId) external view returns (DeploymentBatch memory);
    function getContractAddress(string memory batchId, string memory contractName) external view returns (address);
}