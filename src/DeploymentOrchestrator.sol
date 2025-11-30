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
 * @dev Main orchestrator for managing complex multi-contract deployment sequences
 */
contract DeploymentOrchestrator is IDeploymentOrchestrator {
    using DependencyResolver for DependencyResolver.DependencyGraph;
    using AddressRegistry for AddressRegistry.Registry;
    using RollbackManager for RollbackManager.RollbackData;
    using DeploymentState for DeploymentState.State;

    // State variables - packed for gas optimization
    struct OrchestratorState {
        address owner;
        uint32 maxGasPerDeployment;
        uint32 deploymentTimeout;
        bool paused;
    }

    OrchestratorState private _state;
    DependencyResolver.DependencyGraph private _dependencyGraph;
    AddressRegistry.Registry private _addressRegistry;
    RollbackManager.RollbackData private _rollbackManager;
    DeploymentState.State private _deploymentState;

    // Events
    event DeploymentSequenceStarted(bytes32 indexed sequenceId, uint256 contractCount);
    event ContractDeploymentStarted(bytes32 indexed sequenceId, string contractName);
    event ContractDeploymentCompleted(bytes32 indexed sequenceId, string contractName, address contractAddress);
    event DeploymentSequenceCompleted(bytes32 indexed sequenceId);
    event DeploymentSequenceRolledBack(bytes32 indexed sequenceId, string reason);
    event OrchestratorPaused();
    event OrchestratorUnpaused();
    event MaxGasPerDeploymentUpdated(uint32 oldValue, uint32 newValue);
    event DeploymentTimeoutUpdated(uint32 oldValue, uint32 newValue);

    // Modifiers
    modifier onlyOwner() {
        if (msg.sender != _state.owner) {
            revert DeploymentErrors.Unauthorized();
        }
        _;
    }

    modifier whenNotPaused() {
        if (_state.paused) {
            revert DeploymentErrors.OrchestratorPaused();
        }
        _;
    }

    modifier validSequenceId(bytes32 sequenceId) {
        if (sequenceId == bytes32(0)) {
            revert DeploymentErrors.InvalidSequenceId();
        }
        _;
    }

    constructor(uint32 _maxGasPerDeployment, uint32 _deploymentTimeout) {
        _state.owner = msg.sender;
        _state.maxGasPerDeployment = _maxGasPerDeployment;
        _state.deploymentTimeout = _deploymentTimeout;
        _state.paused = false;

        _dependencyGraph.initialize();
        _addressRegistry.initialize();
        _rollbackManager.initialize();
        _deploymentState.initialize();
    }

    /**
     * @dev Deploys a sequence of contracts based on dependency order
     */
    function deploySequence(
        bytes32 sequenceId,
        DeploymentConfig[] calldata configs
    ) external override whenNotPaused validSequenceId(sequenceId) {
        if (configs.length == 0) {
            revert DeploymentErrors.EmptyDeploymentSequence();
        }

        if (_deploymentState.isSequenceActive(sequenceId)) {
            revert DeploymentErrors.SequenceAlreadyActive();
        }

        // Start deployment sequence
        _deploymentState.startSequence(sequenceId, configs.length);
        emit DeploymentSequenceStarted(sequenceId, configs.length);

        try {
            // Build dependency graph
            _buildDependencyGraph(sequenceId, configs);
            
            // Get deployment order
            string[] memory deploymentOrder = _dependencyGraph.getDeploymentOrder(sequenceId);
            
            // Deploy contracts in order
            _deployContractsInOrder(sequenceId, configs, deploymentOrder);
            
            // Mark sequence as completed
            _deploymentState.completeSequence(sequenceId);
            emit DeploymentSequenceCompleted(sequenceId);
            
        } catch Error(string memory reason) {
            _handleDeploymentFailure(sequenceId, reason);
        } catch (bytes memory lowLevelData) {
            _handleDeploymentFailure(sequenceId, "Low-level deployment error");
        }
    }

    /**
     * @dev Builds dependency graph for the deployment sequence
     */
    function _buildDependencyGraph(
        bytes32 sequenceId,
        DeploymentConfig[] calldata configs
    ) internal {
        // Clear existing graph for this sequence
        _dependencyGraph.clearSequence(sequenceId);
        
        // Add all contracts to graph
        uint256 configsLength = configs.length;
        for (uint256 i = 0; i < configsLength;) {
            _dependencyGraph.addContract(sequenceId, configs[i].name);
            
            // Add dependencies
            uint256 depsLength = configs[i].dependencies.length;
            for (uint256 j = 0; j < depsLength;) {
                _dependencyGraph.addDependency(
                    sequenceId,
                    configs[i].name,
                    configs[i].dependencies[j]
                );
                unchecked { ++j; }
            }
            unchecked { ++i; }
        }
    }

    /**
     * @dev Deploys contracts in the calculated dependency order
     */
    function _deployContractsInOrder(
        bytes32 sequenceId,
        DeploymentConfig[] calldata configs,
        string[] memory deploymentOrder
    ) internal {
        mapping(string => DeploymentConfig) storage configMap;
        
        // Create mapping for O(1) config lookup
        uint256 configsLength = configs.length;
        for (uint256 i = 0; i < configsLength;) {
            // Note: In actual implementation, we'd need a different approach
            // as we can't create storage mappings in memory
            unchecked { ++i; }
        }
        
        // Deploy each contract
        uint256 orderLength = deploymentOrder.length;
        for (uint256 i = 0; i < orderLength;) {
            string memory contractName = deploymentOrder[i];
            
            emit ContractDeploymentStarted(sequenceId, contractName);
            
            // Find config for this contract
            DeploymentConfig memory config = _findConfigByName(configs, contractName);
            
            // Inject addresses of already deployed dependencies
            bytes memory modifiedBytecode = _injectDependencyAddresses(
                sequenceId,
                config.bytecode,
                config.dependencies
            );
            
            // Deploy contract with gas limit
            address contractAddress = _deployWithGasLimit(modifiedBytecode, _state.maxGasPerDeployment);
            
            // Register deployed address
            _addressRegistry.registerAddress(sequenceId, contractName, contractAddress);
            _rollbackManager.addDeployment(sequenceId, contractAddress);
            
            emit ContractDeploymentCompleted(sequenceId, contractName, contractAddress);
            unchecked { ++i; }
        }
    }

    /**
     * @dev Finds deployment config by contract name
     */
    function _findConfigByName(
        DeploymentConfig[] calldata configs,
        string memory name
    ) internal pure returns (DeploymentConfig memory) {
        uint256 length = configs.length;
        for (uint256 i = 0; i < length;) {
            if (keccak256(bytes(configs[i].name)) == keccak256(bytes(name))) {
                return configs[i];
            }
            unchecked { ++i; }
        }
        revert DeploymentErrors.ContractNotFound(name);
    }

    /**
     * @dev Injects dependency addresses into bytecode
     */
    function _injectDependencyAddresses(
        bytes32 sequenceId,
        bytes memory bytecode,
        string[] memory dependencies
    ) internal view returns (bytes memory) {
        bytes memory modifiedBytecode = bytecode;
        
        uint256 depsLength = dependencies.length;
        for (uint256 i = 0; i < depsLength;) {
            address dependencyAddress = _addressRegistry.getAddress(sequenceId, dependencies[i]);
            modifiedBytecode = _replacePlaceholder(modifiedBytecode, dependencies[i], dependencyAddress);
            unchecked { ++i; }
        }
        
        return modifiedBytecode;
    }

    /**
     * @dev Replaces placeholder in bytecode with actual address
     */
    function _replacePlaceholder(
        bytes memory bytecode,
        string memory placeholder,
        address actualAddress
    ) internal pure returns (bytes memory) {
        // Implementation would replace placeholder bytes with actual address
        // This is a simplified version
        return bytecode;
    }

    /**
     * @dev Deploys contract with gas limit
     */
    function _deployWithGasLimit(
        bytes memory bytecode,
        uint256 gasLimit
    ) internal returns (address deployed) {
        uint256 gasUsed = gasleft();
        
        assembly {
            deployed := create2(0, add(bytecode, 0x20), mload(bytecode), salt())
        }
        
        gasUsed = gasUsed - gasleft();
        
        if (deployed == address(0)) {
            revert DeploymentErrors.DeploymentFailed("Contract creation failed");
        }
        
        if (gasUsed > gasLimit) {
            revert DeploymentErrors.GasLimitExceeded(gasUsed, gasLimit);
        }
    }

    /**
     * @dev Generates deterministic salt for CREATE2
     */
    function salt() internal view returns (bytes32) {
        return keccak256(abi.encodePacked(block.timestamp, msg.sender));
    }

    /**
     * @dev Handles deployment failures and initiates rollback
     */
    function _handleDeploymentFailure(bytes32 sequenceId, string memory reason) internal {
        _deploymentState.failSequence(sequenceId, reason);
        
        try _rollbackManager.rollback(sequenceId) {
            emit DeploymentSequenceRolledBack(sequenceId, reason);
        } catch {
            // Rollback failed - emit additional event for monitoring
            emit DeploymentSequenceRolledBack(sequenceId, string.concat(reason, " - Rollback failed"));
        }
    }

    /**
     * @dev Emergency pause function
     */
    function pause() external onlyOwner {
        _state.paused = true;
        emit OrchestratorPaused();
    }

    /**
     * @dev Unpause function
     */
    function unpause() external onlyOwner {
        _state.paused = false;
        emit OrchestratorUnpaused();
    }

    /**
     * @dev Update maximum gas per deployment
     */
    function setMaxGasPerDeployment(uint32 newMaxGas) external onlyOwner {
        uint32 oldValue = _state.maxGasPerDeployment;
        _state.maxGasPerDeployment = newMaxGas;
        emit MaxGasPerDeploymentUpdated(oldValue, newMaxGas);
    }

    /**
     * @dev Update deployment timeout
     */
    function setDeploymentTimeout(uint32 newTimeout) external onlyOwner {
        uint32 oldValue = _state.deploymentTimeout;
        _state.deploymentTimeout = newTimeout;
        emit DeploymentTimeoutUpdated(oldValue, newTimeout);
    }

    // View functions
    function getSequenceStatus(bytes32 sequenceId) external view returns (DeploymentStatus) {
        return _deploymentState.getStatus(sequenceId);
    }

    function getDeployedAddress(bytes32 sequenceId, string calldata contractName) external view returns (address) {
        return _addressRegistry.getAddress(sequenceId, contractName);
    }

    function isSequenceActive(bytes32 sequenceId) external view returns (bool) {
        return _deploymentState.isSequenceActive(sequenceId);
    }

    function getOwner() external view returns (address) {
        return _state.owner;
    }

    function isPaused() external view returns (bool) {
        return _state.paused;
    }

    function getMaxGasPerDeployment() external view returns (uint32) {
        return _state.maxGasPerDeployment;
    }

    function getDeploymentTimeout() external view returns (uint32) {
        return _state.deploymentTimeout;
    }
}