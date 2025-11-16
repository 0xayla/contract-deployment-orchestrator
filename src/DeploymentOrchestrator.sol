// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "./interfaces/IDeploymentOrchestrator.sol";
import "./interfaces/IDependencyResolver.sol";
import "./interfaces/IAddressRegistry.sol";
import "./interfaces/IRollbackManager.sol";
import "./libraries/DeploymentErrors.sol";
import "./libraries/DependencyResolver.sol";
import "./libraries/AddressRegistry.sol";
import "./libraries/RollbackManager.sol";

/**
 * @title DeploymentOrchestrator
 * @dev Main contract for orchestrating complex multi-contract deployments
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DependencyResolver for DependencyResolver.Graph;
    using AddressRegistry for AddressRegistry.Registry;
    using RollbackManager for RollbackManager.State;

    DependencyResolver.Graph private _dependencyGraph;
    AddressRegistry.Registry private _addressRegistry;
    RollbackManager.State private _rollbackState;
    
    mapping(bytes32 => DeploymentPlan) private _deploymentPlans;
    mapping(bytes32 => DeploymentStatus) private _deploymentStatuses;
    
    address private _owner;
    bool private _locked;
    
    modifier onlyOwner() {
        if (msg.sender != _owner) {
            revert DeploymentErrors.UnauthorizedAccess(msg.sender, _owner);
        }
        _;
    }
    
    modifier notLocked() {
        if (_locked) {
            revert DeploymentErrors.OrchestratorLocked();
        }
        _;
    }
    
    modifier validPlanId(bytes32 planId) {
        if (_deploymentPlans[planId].id == bytes32(0)) {
            revert DeploymentErrors.InvalidDeploymentPlan(planId);
        }
        _;
    }

    constructor() {
        _owner = msg.sender;
        _dependencyGraph.initialize();
        _addressRegistry.initialize();
        _rollbackState.initialize();
    }

    /**
     * @dev Creates a new deployment plan with optimized gas usage
     */
    function createDeploymentPlan(
        bytes32 planId,
        ContractSpec[] calldata contracts,
        Dependency[] calldata dependencies
    ) external onlyOwner notLocked {
        if (planId == bytes32(0)) {
            revert DeploymentErrors.InvalidPlanId();
        }
        
        if (_deploymentPlans[planId].id != bytes32(0)) {
            revert DeploymentErrors.PlanAlreadyExists(planId);
        }
        
        if (contracts.length == 0) {
            revert DeploymentErrors.EmptyContractList();
        }

        // Cache length to save gas
        uint256 contractsLength = contracts.length;
        uint256 dependenciesLength = dependencies.length;
        
        DeploymentPlan storage plan = _deploymentPlans[planId];
        plan.id = planId;
        
        // Use unchecked blocks for gas optimization where overflow is impossible
        unchecked {
            for (uint256 i = 0; i < contractsLength; ++i) {
                if (contracts[i].name == bytes32(0)) {
                    revert DeploymentErrors.InvalidContractName(i);
                }
                plan.contracts.push(contracts[i]);
                _dependencyGraph.addNode(contracts[i].name);
            }
            
            for (uint256 i = 0; i < dependenciesLength; ++i) {
                _dependencyGraph.addDependency(
                    dependencies[i].dependent,
                    dependencies[i].dependency
                );
            }
        }
        
        _deploymentStatuses[planId] = DeploymentStatus.Created;
        
        emit DeploymentPlanCreated(planId, contractsLength, dependenciesLength);
    }

    /**
     * @dev Executes deployment plan with improved error handling
     */
    function executeDeploymentPlan(bytes32 planId) 
        external 
        onlyOwner 
        validPlanId(planId) 
        returns (bool success) 
    {
        DeploymentStatus currentStatus = _deploymentStatuses[planId];
        if (currentStatus != DeploymentStatus.Created && currentStatus != DeploymentStatus.Failed) {
            revert DeploymentErrors.InvalidDeploymentState(planId, currentStatus);
        }
        
        _deploymentStatuses[planId] = DeploymentStatus.InProgress;
        _rollbackState.startDeployment(planId);
        
        try this._executeDeploymentInternal(planId) {
            _deploymentStatuses[planId] = DeploymentStatus.Completed;
            emit DeploymentCompleted(planId);
            return true;
        } catch Error(string memory reason) {
            _deploymentStatuses[planId] = DeploymentStatus.Failed;
            emit DeploymentFailed(planId, reason);
            
            // Attempt automatic rollback
            try this._performRollback(planId) {
                emit RollbackCompleted(planId);
            } catch {
                emit RollbackFailed(planId);
            }
            
            return false;
        } catch (bytes memory lowLevelData) {
            _deploymentStatuses[planId] = DeploymentStatus.Failed;
            emit DeploymentFailed(planId, "Low-level deployment error");
            
            // Attempt automatic rollback for low-level errors too
            try this._performRollback(planId) {
                emit RollbackCompleted(planId);
            } catch {
                emit RollbackFailed(planId);
            }
            
            return false;
        }
    }
    
    /**
     * @dev Internal deployment execution with gas optimizations
     */
    function _executeDeploymentInternal(bytes32 planId) external {
        if (msg.sender != address(this)) {
            revert DeploymentErrors.UnauthorizedAccess(msg.sender, address(this));
        }
        
        DeploymentPlan storage plan = _deploymentPlans[planId];
        bytes32[] memory deploymentOrder = _dependencyGraph.getDeploymentOrder();
        
        uint256 orderLength = deploymentOrder.length;
        unchecked {
            for (uint256 i = 0; i < orderLength; ++i) {
                bytes32 contractName = deploymentOrder[i];
                ContractSpec memory spec = _findContractSpec(plan, contractName);
                
                address deployedAddress = _deployContract(spec);
                _addressRegistry.registerAddress(contractName, deployedAddress);
                _rollbackState.recordDeployment(planId, contractName, deployedAddress);
                
                emit ContractDeployed(planId, contractName, deployedAddress);
            }
        }
    }
    
    /**
     * @dev Internal rollback with better error recovery
     */
    function _performRollback(bytes32 planId) external {
        if (msg.sender != address(this)) {
            revert DeploymentErrors.UnauthorizedAccess(msg.sender, address(this));
        }
        
        _rollbackState.executeRollback(planId);
    }
    
    /**
     * @dev Optimized contract spec finder
     */
    function _findContractSpec(DeploymentPlan storage plan, bytes32 contractName) 
        private 
        view 
        returns (ContractSpec memory) 
    {
        uint256 length = plan.contracts.length;
        unchecked {
            for (uint256 i = 0; i < length; ++i) {
                if (plan.contracts[i].name == contractName) {
                    return plan.contracts[i];
                }
            }
        }
        revert DeploymentErrors.ContractNotFound(contractName);
    }
    
    /**
     * @dev Simplified contract deployment
     */
    function _deployContract(ContractSpec memory spec) private returns (address) {
        bytes memory bytecode = spec.bytecode;
        address deployedAddress;
        
        assembly {
            deployedAddress := create2(
                0,
                add(bytecode, 0x20),
                mload(bytecode),
                spec.salt
            )
        }
        
        if (deployedAddress == address(0)) {
            revert DeploymentErrors.DeploymentFailed(spec.name);
        }
        
        return deployedAddress;
    }

    // View functions with gas optimizations
    function getDeploymentStatus(bytes32 planId) 
        external 
        view 
        returns (DeploymentStatus) 
    {
        return _deploymentStatuses[planId];
    }
    
    function getContractAddress(bytes32 contractName) 
        external 
        view 
        returns (address) 
    {
        return _addressRegistry.getAddress(contractName);
    }
    
    function owner() external view returns (address) {
        return _owner;
    }
}