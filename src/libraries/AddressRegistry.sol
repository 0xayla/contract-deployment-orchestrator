// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "../interfaces/IAddressRegistry.sol";
import "./DeploymentErrors.sol";

/**
 * @title AddressRegistry
 * @dev Implementation of contract address registry for deployment orchestration
 */
library AddressRegistry {
    struct Registry {
        mapping(string => address) addresses;
        mapping(string => bool) exists;
        string[] names;
    }
    
    /**
     * @dev Register a new contract address
     * @param registry The registry storage struct
     * @param name The unique name identifier for the contract
     * @param contractAddress The address of the deployed contract
     */
    function registerAddress(
        Registry storage registry,
        string memory name,
        address contractAddress
    ) internal {
        if (bytes(name).length == 0) {
            revert DeploymentErrors.EmptyContractName();
        }
        
        if (contractAddress == address(0)) {
            revert DeploymentErrors.ZeroAddress();
        }
        
        if (registry.exists[name]) {
            revert DeploymentErrors.ContractAlreadyExists(name);
        }
        
        registry.addresses[name] = contractAddress;
        registry.exists[name] = true;
        registry.names.push(name);
    }
    
    /**
     * @dev Update an existing contract address
     * @param registry The registry storage struct
     * @param name The name identifier of the contract
     * @param newAddress The new address to register
     */
    function updateAddress(
        Registry storage registry,
        string memory name,
        address newAddress
    ) internal {
        if (!registry.exists[name]) {
            revert DeploymentErrors.ContractNotFound(name);
        }
        
        if (newAddress == address(0)) {
            revert DeploymentErrors.ZeroAddress();
        }
        
        registry.addresses[name] = newAddress;
    }
    
    /**
     * @dev Remove a contract address from the registry
     * @param registry The registry storage struct
     * @param name The name identifier of the contract to remove
     */
    function removeAddress(
        Registry storage registry,
        string memory name
    ) internal {
        if (!registry.exists[name]) {
            revert DeploymentErrors.ContractNotFound(name);
        }
        
        delete registry.addresses[name];
        registry.exists[name] = false;
        
        // Remove from names array
        for (uint256 i = 0; i < registry.names.length; i++) {
            if (keccak256(bytes(registry.names[i])) == keccak256(bytes(name))) {
                registry.names[i] = registry.names[registry.names.length - 1];
                registry.names.pop();
                break;
            }
        }
    }
    
    /**
     * @dev Get the address of a registered contract
     * @param registry The registry storage struct
     * @param name The name identifier of the contract
     * @return The contract address, or zero address if not found
     */
    function getAddress(
        Registry storage registry,
        string memory name
    ) internal view returns (address) {
        return registry.addresses[name];
    }
    
    /**
     * @dev Check if a contract name is registered
     * @param registry The registry storage struct
     * @param name The name identifier to check
     * @return True if the name is registered, false otherwise
     */
    function isRegistered(
        Registry storage registry,
        string memory name
    ) internal view returns (bool) {
        return registry.exists[name];
    }
    
    /**
     * @dev Get all registered contract names
     * @param registry The registry storage struct
     * @return Array of all registered contract names
     */
    function getAllNames(
        Registry storage registry
    ) internal view returns (string[] memory) {
        return registry.names;
    }
    
    /**
     * @dev Get the total number of registered contracts
     * @param registry The registry storage struct
     * @return The count of registered contracts
     */
    function getRegistrySize(
        Registry storage registry
    ) internal view returns (uint256) {
        return registry.names.length;
    }
}