// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PaymentController} from "../src/PaymentController.sol";

/**
 * @title DeployPaymentController
 * @dev Deployment script for PaymentController contract on Base Sepolia
 */
contract DeployPaymentController is Script {
    // Base Sepolia network configuration
    struct NetworkConfig {
        address usdcToken;
        address ethUsdPriceFeed;
        uint256 subscriptionPriceUsd;
        string networkName;
    }

    function run() external returns (PaymentController) {
        NetworkConfig memory config = getNetworkConfig();
        
        // Get NFT contract address from environment
        address nftContract = vm.envAddress("NFT_CONTRACT_ADDRESS");
        
        // Validate all addresses are set
        require(nftContract != address(0), "NFT_CONTRACT_ADDRESS not set in .env");
        require(config.usdcToken != address(0), "Invalid USDC token address");
        require(config.ethUsdPriceFeed != address(0), "Invalid ETH/USD price feed address");
        
        console.log("=== PaymentController Deployment ===");
        console.log("Network:", config.networkName);
        console.log("NFT Contract:", nftContract);
        console.log("USDC Token:", config.usdcToken);
        console.log("ETH/USD Price Feed:", config.ethUsdPriceFeed);
        console.log("Subscription Price (USD):", config.subscriptionPriceUsd);
        
        // Start broadcasting transactions
        vm.startBroadcast();
        
        // Deploy PaymentController contract
        PaymentController paymentController = new PaymentController(
            nftContract,
            config.usdcToken,
            config.ethUsdPriceFeed,
            config.subscriptionPriceUsd
        );
        
        vm.stopBroadcast();
        
        console.log("=== Deployment Successful ===");
        console.log("PaymentController deployed at:", address(paymentController));
        
        // Perform post-deployment validation
        validateDeployment(paymentController, nftContract, config);
        
        return paymentController;
    }
    
    function getNetworkConfig() internal view returns (NetworkConfig memory) {
        if (block.chainid == 84532) {
            // Base Sepolia configuration
            return NetworkConfig({
                usdcToken: 0x036CbD53842c5426634e7929541eC2318f3dCF7e,
                ethUsdPriceFeed: 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1,
                subscriptionPriceUsd: vm.envUint("SUBSCRIPTION_PRICE_USD"),
                networkName: "Base Sepolia"
            });
        } else {
            revert("Unsupported network");
        }
    }
    
    function validateDeployment(
        PaymentController paymentController,
        address expectedNftContract,
        NetworkConfig memory config
    ) internal view {
        console.log("=== Post-Deployment Validation ===");
        
        // Validate immutable addresses
        require(
            paymentController.NFT_CONTRACT() == expectedNftContract,
            "NFT contract address mismatch"
        );
        require(
            paymentController.USDC_TOKEN() == config.usdcToken,
            "USDC token address mismatch"
        );
        require(
            paymentController.ETH_USD_PRICE_FEED() == config.ethUsdPriceFeed,
            "ETH/USD price feed address mismatch"
        );
        
        // Validate subscription price
        require(
            paymentController.subscriptionPriceUsd() == config.subscriptionPriceUsd,
            "Subscription price mismatch"
        );
        
        // Validate owner
        require(
            paymentController.owner() == msg.sender,
            "Owner not set correctly"
        );
        
        // Validate contract is not paused
        require(
            !paymentController.paused(),
            "Contract should not be paused after deployment"
        );
        
        // Test price feed functionality
        try paymentController.getETHPriceInUSD() returns (uint256 price) {
            require(price > 0, "Price feed not working");
            console.log("ETH/USD Price:", price);
        } catch {
            console.log("WARNING: Price feed test failed");
        }
        
        console.log("All validation checks passed!");
    }
}