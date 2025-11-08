// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PaymentController} from "../src/PaymentController.sol";

/**
 * @title TestDeployment
 * @dev Test script for deployment process without actually deploying
 */
contract TestDeployment is Script {
    function run() external {
        console.log("=== Deployment Test ===");
        
        // Test environment variable loading
        testEnvironmentVariables();
        
        // Test network configuration
        testNetworkConfiguration();
        
        // Test constructor parameters
        testConstructorParameters();
        
        console.log("=== All Tests Passed ===");
        console.log("Ready for actual deployment!");
    }
    
    function testEnvironmentVariables() internal view {
        console.log("\n--- Testing Environment Variables ---");
        
        // Test required environment variables
        try vm.envAddress("NFT_CONTRACT_ADDRESS") returns (address nftContract) {
            console.log("OK NFT_CONTRACT_ADDRESS:", nftContract);
            require(nftContract != address(0), "NFT contract address is zero");
        } catch {
            console.log("ERROR NFT_CONTRACT_ADDRESS not set or invalid");
            revert("NFT_CONTRACT_ADDRESS required");
        }
        
        try vm.envUint("SUBSCRIPTION_PRICE_USD") returns (uint256 price) {
            console.log("OK SUBSCRIPTION_PRICE_USD:", price);
            require(price > 0, "Subscription price must be positive");
            require(price == 25000000000000000000, "Expected $25 USD");
        } catch {
            console.log("ERROR SUBSCRIPTION_PRICE_USD not set or invalid");
            revert("SUBSCRIPTION_PRICE_USD required");
        }
        
        // Test optional environment variables
        try vm.envString("BASESCAN_API_KEY") returns (string memory apiKey) {
            require(bytes(apiKey).length > 0, "API key is empty");
            console.log("OK BASESCAN_API_KEY set");
        } catch {
            console.log("WARNING BASESCAN_API_KEY not set (verification will fail)");
        }
    }
    
    function testNetworkConfiguration() internal view {
        console.log("\n--- Testing Network Configuration ---");
        
        if (block.chainid == 84532) {
            console.log("OK Connected to Base Sepolia (Chain ID: 84532)");
        } else {
            console.log("ERROR Wrong network. Expected Base Sepolia (84532), got:", block.chainid);
            revert("Wrong network");
        }
        
        // Test Base Sepolia addresses
        address expectedUsdc = 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
        address expectedPriceFeed = 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1;
        
        console.log("OK USDC Token Address:", expectedUsdc);
        console.log("OK ETH/USD Price Feed:", expectedPriceFeed);
    }
    
    function testConstructorParameters() internal view {
        console.log("\n--- Testing Constructor Parameters ---");
        
        address nftContract = vm.envAddress("NFT_CONTRACT_ADDRESS");
        address usdcToken = 0x036CbD53842c5426634e7929541eC2318f3dCF7e;
        address ethUsdPriceFeed = 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1;
        uint256 subscriptionPriceUsd = vm.envUint("SUBSCRIPTION_PRICE_USD");
        
        // Validate all parameters
        require(nftContract != address(0), "NFT contract address is zero");
        require(usdcToken != address(0), "USDC token address is zero");
        require(ethUsdPriceFeed != address(0), "Price feed address is zero");
        require(subscriptionPriceUsd > 0, "Subscription price is zero");
        
        console.log("OK All constructor parameters valid");
        console.log("  NFT Contract:", nftContract);
        console.log("  USDC Token:", usdcToken);
        console.log("  ETH/USD Price Feed:", ethUsdPriceFeed);
        console.log("  Subscription Price:", subscriptionPriceUsd);
    }
}