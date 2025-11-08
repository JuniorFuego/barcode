// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title ValidateDeployment
 * @dev Comprehensive validation script for deployed PaymentController contract
 */
contract ValidateDeployment is Script {
    PaymentController public paymentController;
    
    function run() external {
        address paymentControllerAddress = vm.envAddress("PAYMENT_CONTROLLER_ADDRESS");
        paymentController = PaymentController(paymentControllerAddress);
        
        console.log("=== Deployment Validation ===");
        console.log("Validating contract at:", paymentControllerAddress);
        
        // Run all validation checks
        validateContractState();
        validatePriceFeed();
        validateTokenIntegration();
        validateAccessControl();
        validateEmergencyControls();
        
        console.log("=== Validation Complete ===");
        console.log("All checks passed! Contract is ready for use.");
    }
    
    function validateContractState() internal view {
        console.log("\n--- Contract State Validation ---");
        
        // Check immutable addresses
        address nftContract = paymentController.NFT_CONTRACT();
        address usdcToken = paymentController.USDC_TOKEN();
        address ethUsdPriceFeed = paymentController.ETH_USD_PRICE_FEED();
        
        console.log("NFT Contract:", nftContract);
        console.log("USDC Token:", usdcToken);
        console.log("ETH/USD Price Feed:", ethUsdPriceFeed);
        
        require(nftContract != address(0), "NFT contract address is zero");
        require(usdcToken != address(0), "USDC token address is zero");
        require(ethUsdPriceFeed != address(0), "Price feed address is zero");
        
        // Check subscription price
        uint256 subscriptionPrice = paymentController.subscriptionPriceUsd();
        console.log("Subscription Price (USD):", subscriptionPrice);
        require(subscriptionPrice > 0, "Subscription price not set");
        
        // Check owner
        address owner = paymentController.owner();
        console.log("Contract Owner:", owner);
        require(owner != address(0), "Owner not set");
        
        // Check pause state
        bool isPaused = paymentController.paused();
        console.log("Contract Paused:", isPaused);
        
        console.log("OK Contract state validation passed");
    }
    
    function validatePriceFeed() internal view {
        console.log("\n--- Price Feed Validation ---");
        
        try paymentController.getETHPriceInUSD() returns (uint256 ethPrice) {
            console.log("Current ETH/USD Price:", ethPrice);
            require(ethPrice > 0, "Invalid ETH price");
            
            // Check if price is within reasonable bounds
            uint256 minPrice = 100 * 10**18; // $100
            uint256 maxPrice = 100000 * 10**18; // $100,000
            require(ethPrice >= minPrice && ethPrice <= maxPrice, "ETH price out of bounds");
            
            // Test ETH amount calculation
            uint256 ethAmount = paymentController.calculateETHAmount();
            console.log("Required ETH Amount:", ethAmount);
            require(ethAmount > 0, "Invalid ETH amount calculation");
            
            console.log("OK Price feed validation passed");
        } catch Error(string memory reason) {
            console.log("ERROR Price feed validation failed:", reason);
            revert("Price feed not working");
        }
    }
    
    function validateTokenIntegration() internal view {
        console.log("\n--- Token Integration Validation ---");
        
        address usdcToken = paymentController.USDC_TOKEN();
        IERC20 usdc = IERC20(usdcToken);
        
        // Check USDC token contract exists and has expected interface
        try usdc.totalSupply() returns (uint256 totalSupply) {
            console.log("USDC Total Supply:", totalSupply);
            require(totalSupply > 0, "USDC token not valid");
            console.log("OK USDC token integration validated");
        } catch {
            console.log("ERROR USDC token validation failed");
            revert("USDC token integration failed");
        }
        
        // Note: USDC should have 6 decimals, but we can't check via IERC20 interface
        console.log("Note: USDC expected to have 6 decimals (not verified via interface)");
    }
    
    function validateAccessControl() internal view {
        console.log("\n--- Access Control Validation ---");
        
        address owner = paymentController.owner();
        address pendingOwner = paymentController.pendingOwner();
        
        console.log("Current Owner:", owner);
        console.log("Pending Owner:", pendingOwner);
        
        require(owner != address(0), "Owner not set");
        
        // Validate constants
        uint256 priceDecimals = paymentController.PRICE_DECIMALS();
        uint256 chainlinkDecimals = paymentController.CHAINLINK_DECIMALS();
        uint256 stalenessThreshold = paymentController.PRICE_STALENESS_THRESHOLD();
        
        require(priceDecimals == 18, "Price decimals should be 18");
        require(chainlinkDecimals == 8, "Chainlink decimals should be 8");
        require(stalenessThreshold == 3600, "Staleness threshold should be 1 hour");
        
        console.log("OK Access control validation passed");
    }
    
    function validateEmergencyControls() internal view {
        console.log("\n--- Emergency Controls Validation ---");
        
        // Check that contract is not paused initially
        bool isPaused = paymentController.paused();
        require(!isPaused, "Contract should not be paused after deployment");
        
        console.log("Contract Pause State:", isPaused);
        console.log("OK Emergency controls validation passed");
    }
}