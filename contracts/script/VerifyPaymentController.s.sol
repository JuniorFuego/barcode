// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";

/**
 * @title VerifyPaymentController
 * @dev Script for verifying PaymentController contract on block explorer
 */
contract VerifyPaymentController is Script {
    function run() external {
        // Get contract address from environment or command line
        address paymentControllerAddress = vm.envAddress("PAYMENT_CONTROLLER_ADDRESS");
        
        // Get constructor arguments
        address nftContract = vm.envAddress("NFT_CONTRACT_ADDRESS");
        address usdcToken = getUsdcTokenAddress();
        address ethUsdPriceFeed = getEthUsdPriceFeedAddress();
        uint256 subscriptionPriceUsd = vm.envUint("SUBSCRIPTION_PRICE_USD");
        
        console.log("=== Contract Verification ===");
        console.log("Contract Address:", paymentControllerAddress);
        console.log("NFT Contract:", nftContract);
        console.log("USDC Token:", usdcToken);
        console.log("ETH/USD Price Feed:", ethUsdPriceFeed);
        console.log("Subscription Price:", subscriptionPriceUsd);
        
        // Prepare constructor arguments for verification
        bytes memory constructorArgs = abi.encode(
            nftContract,
            usdcToken,
            ethUsdPriceFeed,
            subscriptionPriceUsd
        );
        
        console.log("Constructor args encoded. Use the following command to verify:");
        console.log("forge verify-contract --chain base-sepolia --constructor-args");
        console.logBytes(constructorArgs);
        console.log("--etherscan-api-key $BASESCAN_API_KEY");
        console.log(paymentControllerAddress);
        console.log("src/PaymentController.sol:PaymentController");
    }
    
    function getUsdcTokenAddress() internal view returns (address) {
        if (block.chainid == 84532) {
            return 0x036CbD53842c5426634e7929541eC2318f3dCF7e; // Base Sepolia USDC
        }
        revert("Unsupported network for USDC address");
    }
    
    function getEthUsdPriceFeedAddress() internal view returns (address) {
        if (block.chainid == 84532) {
            return 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1; // Base Sepolia ETH/USD
        }
        revert("Unsupported network for price feed address");
    }
}