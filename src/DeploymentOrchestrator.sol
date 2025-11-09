// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./interfaces/IDeploymentOrchestrator.sol";
import "./interfaces/IDependencyResolver.sol";
import "./libraries/DeploymentErrors.sol";

/**
 * @title DeploymentOrchestrator
 * @dev Main contract for orchestrating multi-contract deployments with dependency resolution
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DeploymentErrors for *;

    IDependencyResolver public immutable dependencyResolver;
    
    mapping(bytes32 => DeploymentConfig) private deploymentConfigs;
    mapping(bytes32 => address) private deployedContracts;
    mapping(bytes32 => DeploymentStatus) private deploymentStatuses;
    
    bytes32[] private deploymentQueue;
    bytes32 public currentDeploymentId;
    
    modifier onlyValidDeployment(bytes32 deploymentId) {
        if (deploymentConfigs[deploymentId].contractBytecode.length == 0) {
            revert DeploymentErrors.InvalidDeploymentId(deploymentId);
        }
        _;
    }

    modifier onlyPendingDeployment(bytes32 deploymentId) {
        if (deploymentStatuses[deploymentId] != DeploymentStatus.Pending) {
            revert DeploymentErrors.InvalidDeploymentStatus(deploymentId, deploymentStatuses[deploymentId]);
        }
        _;
    }

    constructor(address _dependencyResolver) {
        if (_dependencyResolver == address(0)) {
            revert DeploymentErrors.ZeroAddress();
        }
        dependencyResolver = IDependencyResolver(_dependencyResolver);
    }

    /**
     * @dev Register a contract for deployment with its dependencies
     */
    function registerContract(
        bytes32 deploymentId,
        bytes memory contractBytecode,
        bytes32[] memory dependencies,
        bytes memory constructorArgs
    ) external override {
        if (deploymentConfigs[deploymentId].contractBytecode.length != 0) {
            revert DeploymentErrors.DuplicateDeploymentId(deploymentId);
        }
        
        deploymentConfigs[deploymentId] = DeploymentConfig({
            contractBytecode: contractBytecode,
            dependencies: dependencies,
            constructorArgs: constructorArgs
        });
        
        deploymentStatuses[deploymentId] = DeploymentStatus.Pending;
        deploymentQueue.push(deploymentId);
        
        emit ContractRegistered(deploymentId, dependencies);
    }

    /**
     * @dev Execute the full deployment sequence
     */
    function executeDeployment() external override {
        if (deploymentQueue.length == 0) {
            revert DeploymentErrors.EmptyDeploymentQueue();
        }
        
        bytes32[] memory orderedDeployments = dependencyResolver.resolveDeploymentOrder(deploymentQueue);
        
        for (uint256 i = 0; i < orderedDeployments.length; i++) {
            bytes32 deploymentId = orderedDeployments[i];
            currentDeploymentId = deploymentId;
            
            try this.deployContract(deploymentId) {
                deploymentStatuses[deploymentId] = DeploymentStatus.Deployed;
                emit ContractDeployed(deploymentId, deployedContracts[deploymentId]);
            } catch {
                deploymentStatuses[deploymentId] = DeploymentStatus.Failed;
                emit DeploymentFailed(deploymentId);
                revert DeploymentErrors.DeploymentFailed(deploymentId);
            }
        }
        
        currentDeploymentId = bytes32(0);
        emit DeploymentSequenceCompleted(orderedDeployments.length);
    }

    /**
     * @dev Deploy a single contract (internal)
     */
    function deployContract(bytes32 deploymentId) 
        external 
        onlyValidDeployment(deploymentId) 
        onlyPendingDeployment(deploymentId)
    {
        DeploymentConfig memory config = deploymentConfigs[deploymentId];
        
        // Verify all dependencies are deployed
        for (uint256 i = 0; i < config.dependencies.length; i++) {
            if (deploymentStatuses[config.dependencies[i]] != DeploymentStatus.Deployed) {
                revert DeploymentErrors.UnresolvedDependency(deploymentId, config.dependencies[i]);
            }
        }
        
        // Inject dependency addresses into constructor args if needed
        bytes memory finalConstructorArgs = _injectDependencyAddresses(deploymentId, config.constructorArgs);
        
        // Deploy contract
        address deployedAddress;
        assembly {
            deployedAddress := create2(
                0,
                add(config.contractBytecode, 0x20),
                mload(config.contractBytecode),
                deploymentId
            )
        }
        
        if (deployedAddress == address(0)) {
            revert DeploymentErrors.DeploymentFailed(deploymentId);
        }
        
        deployedContracts[deploymentId] = deployedAddress;
    }

    /**
     * @dev Get deployment status
     */
    function getDeploymentStatus(bytes32 deploymentId) 
        external 
        view 
        override 
        returns (DeploymentStatus) 
    {
        return deploymentStatuses[deploymentId];
    }

    /**
     * @dev Get deployed contract address
     */
    function getDeployedContract(bytes32 deploymentId) 
        external 
        view 
        override 
        returns (address) 
    {
        return deployedContracts[deploymentId];
    }

    /**
     * @dev Internal function to inject dependency addresses into constructor args
     */
    function _injectDependencyAddresses(
        bytes32 deploymentId,
        bytes memory constructorArgs
    ) private view returns (bytes memory) {
        // This is a simplified version - in practice, would need more sophisticated
        // argument parsing and injection based on contract ABI
        return constructorArgs;
    }
}