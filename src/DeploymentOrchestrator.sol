// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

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
 * @notice Manages complex multi-contract deployment sequences with dependency resolution
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DependencyResolver for DependencyResolver.DependencyGraph;
    using AddressRegistry for AddressRegistry.Registry;
    using RollbackManager for RollbackManager.RollbackData;
    using DeploymentState for DeploymentState.State;

    DependencyResolver.DependencyGraph private _dependencyGraph;
    AddressRegistry.Registry private _addressRegistry;
    RollbackManager.RollbackData private _rollbackData;
    DeploymentState.State private _deploymentState;
    
    address private _owner;
    bool private _locked;
    
    // Gas optimization: cache deployment order to avoid recalculation
    string[] private _cachedDeploymentOrder;
    bool private _orderCached;
    
    modifier onlyOwner() {
        if (msg.sender != _owner) {
            revert DeploymentErrors.UnauthorizedAccess(msg.sender);
        }
        _;
    }
    
    modifier notLocked() {
        if (_locked) {
            revert DeploymentErrors.OrchestratorLocked();
        }
        _;
    }
    
    modifier validContractName(string memory name) {
        if (bytes(name).length == 0) {
            revert DeploymentErrors.InvalidContractName(name);
        }
        _;
    }

    constructor() {
        _owner = msg.sender;
        _deploymentState.initialize();
        emit OrchestratorInitialized(msg.sender);
    }
    
    function addContract(
        string memory contractName,
        bytes memory bytecode,
        string[] memory dependencies
    ) external onlyOwner notLocked validContractName(contractName) {
        // Validate bytecode is not empty
        if (bytecode.length == 0) {
            revert DeploymentErrors.InvalidBytecode();
        }
        
        // Check for duplicate contract
        if (_deploymentState.hasContract(contractName)) {
            revert DeploymentErrors.ContractAlreadyExists(contractName);
        }
        
        // Add to dependency graph
        _dependencyGraph.addContract(contractName, dependencies);
        
        // Store contract data
        _deploymentState.addContract(contractName, bytecode);
        
        // Invalidate cached order since dependencies changed
        _orderCached = false;
        
        emit ContractAdded(contractName, dependencies.length);
    }
    
    function deployAll() external onlyOwner notLocked {
        if (_deploymentState.getContractCount() == 0) {
            revert DeploymentErrors.NoContractsTodeploy();
        }
        
        _locked = true;
        _deploymentState.startDeployment();
        
        try this._internalDeployAll() {
            _deploymentState.completeDeployment();
            emit DeploymentCompleted(_deploymentState.getContractCount());
        } catch Error(string memory reason) {
            _handleDeploymentFailure(reason);
        } catch (bytes memory lowLevelData) {
            _handleDeploymentFailure("Low-level deployment failure");
        }
        
        _locked = false;
    }
    
    function _internalDeployAll() external {
        // This function is only callable by the contract itself during deployAll
        require(msg.sender == address(this), "Internal function");
        
        string[] memory deploymentOrder = _getDeploymentOrder();
        
        for (uint256 i = 0; i < deploymentOrder.length; ) {
            string memory contractName = deploymentOrder[i];
            _deployContract(contractName);
            
            unchecked {
                ++i;
            }
        }
    }
    
    function _deployContract(string memory contractName) private {
        bytes memory bytecode = _deploymentState.getBytecode(contractName);
        
        // Inject addresses of dependencies
        bytes memory modifiedBytecode = _injectDependencies(contractName, bytecode);
        
        address deployedAddress;
        assembly {
            deployedAddress := create(
                0,
                add(modifiedBytecode, 0x20),
                mload(modifiedBytecode)
            )
        }
        
        if (deployedAddress == address(0)) {
            revert DeploymentErrors.DeploymentFailed(contractName);
        }
        
        _addressRegistry.setAddress(contractName, deployedAddress);
        _rollbackData.addDeployedContract(contractName, deployedAddress);
        _deploymentState.markDeployed(contractName);
        
        emit ContractDeployed(contractName, deployedAddress);
    }
    
    function _injectDependencies(
        string memory contractName,
        bytes memory bytecode
    ) private view returns (bytes memory) {
        string[] memory dependencies = _dependencyGraph.getDependencies(contractName);
        bytes memory modifiedBytecode = bytecode;
        
        for (uint256 i = 0; i < dependencies.length; ) {
            string memory depName = dependencies[i];
            address depAddress = _addressRegistry.getAddress(depName);
            
            if (depAddress == address(0)) {
                revert DeploymentErrors.DependencyNotDeployed(depName);
            }
            
            // Simple address injection (in practice, this would be more sophisticated)
            modifiedBytecode = abi.encodePacked(modifiedBytecode, depAddress);
            
            unchecked {
                ++i;
            }
        }
        
        return modifiedBytecode;
    }
    
    function _getDeploymentOrder() private returns (string[] memory) {
        if (!_orderCached) {
            _cachedDeploymentOrder = _dependencyGraph.getDeploymentOrder();
            _orderCached = true;
        }
        return _cachedDeploymentOrder;
    }
    
    function _handleDeploymentFailure(string memory reason) private {
        _deploymentState.setFailed(reason);
        
        // Attempt rollback
        try _rollbackData.rollback() {
            emit DeploymentRolledBack(reason);
        } catch {
            emit RollbackFailed(reason);
        }
        
        revert DeploymentErrors.DeploymentSequenceFailed(reason);
    }
    
    function rollback() external onlyOwner {
        _rollbackData.rollback();
        _deploymentState.reset();
        _addressRegistry.clear();
        _orderCached = false;
        
        emit DeploymentRolledBack("Manual rollback");
    }
    
    function getDeployedAddress(string memory contractName) 
        external 
        view 
        returns (address) 
    {
        return _addressRegistry.getAddress(contractName);
    }
    
    function getDeploymentOrder() external view returns (string[] memory) {
        return _dependencyGraph.getDeploymentOrder();
    }
    
    function isDeployed(string memory contractName) 
        external 
        view 
        returns (bool) 
    {
        return _deploymentState.isDeployed(contractName);
    }
    
    function getDeploymentStatus() 
        external 
        view 
        returns (DeploymentState.Status) 
    {
        return _deploymentState.getStatus();
    }
}