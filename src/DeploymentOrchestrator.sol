// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./interfaces/IDeploymentOrchestrator.sol";
import "./interfaces/IDependencyResolver.sol";
import "./interfaces/IAddressRegistry.sol";
import "./interfaces/IRollbackManager.sol";
import "./interfaces/IDeploymentState.sol";
import "./libraries/DeploymentErrors.sol";
import "./libraries/DependencyResolver.sol";
import "./libraries/AddressRegistry.sol";
import "./libraries/RollbackManager.sol";
import "./libraries/DeploymentState.sol";

/**
 * @title DeploymentOrchestrator
 * @dev Main orchestrator for managing multi-contract deployment sequences
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DependencyResolver for DependencyResolver.DependencyGraph;
    using AddressRegistry for AddressRegistry.Registry;
    using RollbackManager for RollbackManager.RollbackData;
    using DeploymentState for DeploymentState.State;

    DependencyResolver.DependencyGraph private dependencyGraph;
    AddressRegistry.Registry private addressRegistry;
    RollbackManager.RollbackData private rollbackData;
    DeploymentState.State private deploymentState;
    
    address public owner;
    bool private locked;
    
    modifier onlyOwner() {
        if (msg.sender != owner) revert DeploymentErrors.UnauthorizedAccess();
        _;
    }
    
    modifier nonReentrant() {
        if (locked) revert DeploymentErrors.ReentrantCall();
        locked = true;
        _;
        locked = false;
    }
    
    constructor() {
        owner = msg.sender;
        dependencyGraph.initialize();
        addressRegistry.initialize();
        rollbackData.initialize();
        deploymentState.initialize();
    }
    
    /**
     * @dev Register a new contract for deployment
     */
    function registerContract(
        string memory name,
        bytes memory bytecode,
        bytes memory constructorArgs,
        string[] memory dependencies
    ) external onlyOwner nonReentrant {
        if (bytes(name).length == 0) revert DeploymentErrors.InvalidContractName();
        if (bytecode.length == 0) revert DeploymentErrors.InvalidBytecode();
        
        dependencyGraph.addContract(name, dependencies);
        deploymentState.registerContract(name, bytecode, constructorArgs);
        
        emit ContractRegistered(name, dependencies);
    }
    
    /**
     * @dev Execute deployment sequence
     */
    function executeDeployment() external onlyOwner nonReentrant returns (bool success) {
        if (deploymentState.isDeploymentInProgress()) {
            revert DeploymentErrors.DeploymentInProgress();
        }
        
        deploymentState.startDeployment();
        
        try this._internalExecuteDeployment() {
            deploymentState.completeDeployment();
            emit DeploymentCompleted(true);
            return true;
        } catch {
            deploymentState.failDeployment();
            _executeRollback();
            emit DeploymentCompleted(false);
            return false;
        }
    }
    
    /**
     * @dev Internal deployment execution (separated for try-catch)
     */
    function _internalExecuteDeployment() external {
        if (msg.sender != address(this)) revert DeploymentErrors.UnauthorizedAccess();
        
        string[] memory deploymentOrder = dependencyGraph.getDeploymentOrder();
        
        for (uint256 i = 0; i < deploymentOrder.length; i++) {
            string memory contractName = deploymentOrder[i];
            address deployedAddress = _deployContract(contractName);
            
            addressRegistry.setAddress(contractName, deployedAddress);
            rollbackData.addDeployedContract(contractName, deployedAddress);
            
            emit ContractDeployed(contractName, deployedAddress);
        }
    }
    
    /**
     * @dev Deploy a single contract
     */
    function _deployContract(string memory name) private returns (address) {
        (bytes memory bytecode, bytes memory constructorArgs) = deploymentState.getContractData(name);
        
        // Inject dependency addresses into constructor args if needed
        bytes memory finalArgs = _injectDependencies(name, constructorArgs);
        bytes memory deploymentCode = abi.encodePacked(bytecode, finalArgs);
        
        address deployed;
        assembly {
            deployed := create2(0, add(deploymentCode, 0x20), mload(deploymentCode), salt)
            if iszero(extcodesize(deployed)) {
                revert(0, 0)
            }
        }
        
        if (deployed == address(0)) {
            revert DeploymentErrors.DeploymentFailed(name);
        }
        
        return deployed;
    }
    
    /**
     * @dev Inject dependency addresses into constructor arguments
     */
    function _injectDependencies(
        string memory contractName, 
        bytes memory constructorArgs
    ) private view returns (bytes memory) {
        string[] memory deps = dependencyGraph.getDependencies(contractName);
        
        if (deps.length == 0) {
            return constructorArgs;
        }
        
        // Simple implementation - assumes addresses are appended to constructor args
        bytes memory injectedArgs = constructorArgs;
        
        for (uint256 i = 0; i < deps.length; i++) {
            address depAddress = addressRegistry.getAddress(deps[i]);
            injectedArgs = abi.encodePacked(injectedArgs, depAddress);
        }
        
        return injectedArgs;
    }
    
    /**
     * @dev Execute rollback of failed deployment
     */
    function _executeRollback() private {
        rollbackData.executeRollback();
        addressRegistry.clear();
        deploymentState.reset();
        
        emit RollbackExecuted();
    }
    
    /**
     * @dev Manual rollback function
     */
    function rollback() external onlyOwner nonReentrant {
        _executeRollback();
    }
    
    /**
     * @dev Get deployment status
     */
    function getDeploymentStatus() external view returns (
        bool inProgress,
        bool completed,
        uint256 deployedCount,
        uint256 totalCount
    ) {
        return deploymentState.getStatus();
    }
    
    /**
     * @dev Get deployed contract address
     */
    function getContractAddress(string memory name) external view returns (address) {
        return addressRegistry.getAddress(name);
    }
    
    /**
     * @dev Get deployment order
     */
    function getDeploymentOrder() external view returns (string[] memory) {
        return dependencyGraph.getDeploymentOrder();
    }
    
    /**
     * @dev Transfer ownership
     */
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert DeploymentErrors.InvalidAddress();
        owner = newOwner;
        emit OwnershipTransferred(msg.sender, newOwner);
    }
    
    // Salt for create2 deployments
    bytes32 private constant salt = keccak256("DeploymentOrchestrator.v1");
    
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
}