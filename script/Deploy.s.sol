// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {DeploymentOrchestrator} from "../src/DeploymentOrchestrator.sol";

/**
 * @title Deploy
 * @notice Deployment script for the DeploymentOrchestrator contract
 */
contract Deploy is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy the main DeploymentOrchestrator contract
        DeploymentOrchestrator orchestrator = new DeploymentOrchestrator();
        
        console.log("DeploymentOrchestrator deployed at:", address(orchestrator));
        
        vm.stopBroadcast();
        
        // Write deployment addresses to file
        string memory json = string.concat(
            '{"DeploymentOrchestrator": "',
            vm.toString(address(orchestrator)),
            '"}'
        );
        
        vm.writeFile("./deployments/latest.json", json);
        console.log("Deployment addresses written to ./deployments/latest.json");
    }
}