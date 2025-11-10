// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title IAddressRegistry
 * @dev Interface for managing deployed contract addresses
 */
interface IAddressRegistry {
    /**
     * @dev Emitted when a contract address is registered
     * @param name The name identifier of the contract
     * @param contractAddress The deployed contract address
     */
    event AddressRegistered(string indexed name, address indexed contractAddress);
    
    /**
     * @dev Emitted when a contract address is updated
     * @param name The name identifier of the contract
     * @param oldAddress The previous contract address
     * @param newAddress The new contract address
     */
    event AddressUpdated(string indexed name, address indexed oldAddress, address indexed newAddress);
    
    /**
     * @dev Emitted when a contract address is removed
     * @param name The name identifier of the contract
     * @param contractAddress The removed contract address
     */
    event AddressRemoved(string indexed name, address indexed contractAddress);
    
    /**
     * @dev Register a new contract address
     * @param name The unique name identifier for the contract
     * @param contractAddress The address of the deployed contract
     */
    function registerAddress(string memory name, address contractAddress) external;
    
    /**
     * @dev Update an existing contract address
     * @param name The name identifier of the contract
     * @param newAddress The new address to register
     */
    function updateAddress(string memory name, address newAddress) external;
    
    /**
     * @dev Remove a contract address from the registry
     * @param name The name identifier of the contract to remove
     */
    function removeAddress(string memory name) external;
    
    /**
     * @dev Get the address of a registered contract
     * @param name The name identifier of the contract
     * @return The contract address, or zero address if not found
     */
    function getAddress(string memory name) external view returns (address);
    
    /**
     * @dev Check if a contract name is registered
     * @param name The name identifier to check
     * @return True if the name is registered, false otherwise
     */
    function isRegistered(string memory name) external view returns (bool);
    
    /**
     * @dev Get all registered contract names
     * @return Array of all registered contract names
     */
    function getAllNames() external view returns (string[] memory);
    
    /**
     * @dev Get the total number of registered contracts
     * @return The count of registered contracts
     */
    function getRegistrySize() external view returns (uint256);
}