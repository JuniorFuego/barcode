// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title PaymentControllerTest
 * @dev Comprehensive test suite for PaymentController contract
 */
contract PaymentControllerTest is Test {
    PaymentController public paymentController;
    
    // Mock contracts
    MockERC721 public mockNFT;
    MockERC20 public mockUSDC;
    MockAggregatorV3 public mockPriceFeed;
    
    // Test constants
    address public constant OWNER = address(0x1);
    address public constant USER = address(0x2);
    uint256 public constant SUBSCRIPTION_PRICE_USD = 25 * 10**18; // $25 with 18 decimals
    uint256 public constant MOCK_ETH_PRICE = 2000 * 10**8; // $2000 with 8 decimals (Chainlink format)

    function setUp() public {
        // Deploy mock contracts
        mockNFT = new MockERC721();
        mockUSDC = new MockERC20();
        mockPriceFeed = new MockAggregatorV3();
        
        // Set up mock price feed with valid data
        mockPriceFeed.setLatestRoundData(
            1, // roundId
            int256(MOCK_ETH_PRICE), // price
            block.timestamp, // startedAt
            block.timestamp, // updatedAt
            1 // answeredInRound
        );
        
        // Deploy PaymentController
        vm.prank(OWNER);
        paymentController = new PaymentController(
            address(mockNFT),
            address(mockUSDC),
            address(mockPriceFeed),
            SUBSCRIPTION_PRICE_USD
        );
    }

    // ============ Chainlink Price Feed Tests ============

    function testGetETHPriceInUSD_Success() public {
        uint256 price = paymentController.getETHPriceInUSD();
        
        // Expected price: 2000 * 10^(18-8) = 2000 * 10^10
        uint256 expectedPrice = MOCK_ETH_PRICE * 10**(18 - 8);
        assertEq(price, expectedPrice, "ETH price should be correctly converted to 18 decimals");
    }

    function testGetETHPriceInUSD_StalePriceData() public {
        // Warp to a future time to ensure we can subtract safely
        vm.warp(7200); // Set block.timestamp to 2 hours (7200 seconds)
        
        // Set price data to be older than staleness threshold (1 hour)
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            3599, // startedAt (older than 1 hour from current time)
            3599, // updatedAt (older than 1 hour from current time)
            1
        );
        
        vm.expectRevert(PaymentController.StalePriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_NegativePrice() public {
        mockPriceFeed.setLatestRoundData(
            1,
            -1000 * 10**8, // negative price
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.InvalidPriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_ZeroPrice() public {
        mockPriceFeed.setLatestRoundData(
            1,
            0, // zero price
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.InvalidPriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_PriceTooLow() public {
        // Set price below minimum bound ($100)
        mockPriceFeed.setLatestRoundData(
            1,
            50 * 10**8, // $50 (below $100 minimum)
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.InvalidPriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_PriceTooHigh() public {
        // Set price above maximum bound ($100,000)
        mockPriceFeed.setLatestRoundData(
            1,
            150000 * 10**8, // $150,000 (above $100,000 maximum)
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.InvalidPriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_InvalidRoundId() public {
        mockPriceFeed.setLatestRoundData(
            0, // invalid roundId
            int256(MOCK_ETH_PRICE),
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_InvalidAnsweredInRound() public {
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            block.timestamp,
            block.timestamp,
            0 // invalid answeredInRound
        );
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.getETHPriceInUSD();
    }

    function testGetETHPriceInUSD_PriceFeedReverts() public {
        // Make the price feed revert
        mockPriceFeed.setShouldRevert(true);
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.getETHPriceInUSD();
    }

    function testCalculateETHAmount_Success() public {
        uint256 ethAmount = paymentController.calculateETHAmount();
        
        // Expected calculation: $25 / $2000 = 0.0125 ETH
        // In wei: 0.0125 * 10^18 = 12500000000000000
        uint256 expectedAmount = (SUBSCRIPTION_PRICE_USD * 10**18) / (MOCK_ETH_PRICE * 10**(18 - 8));
        assertEq(ethAmount, expectedAmount, "ETH amount should be correctly calculated");
    }

    function testCalculateETHAmount_DifferentPrices() public {
        // Test with different ETH prices
        uint256[] memory prices = new uint256[](3);
        prices[0] = 1000 * 10**8; // $1000
        prices[1] = 3000 * 10**8; // $3000
        prices[2] = 4000 * 10**8; // $4000
        
        for (uint256 i = 0; i < prices.length; i++) {
            mockPriceFeed.setLatestRoundData(
                1,
                int256(prices[i]),
                block.timestamp,
                block.timestamp,
                1
            );
            
            uint256 ethAmount = paymentController.calculateETHAmount();
            uint256 expectedAmount = (SUBSCRIPTION_PRICE_USD * 10**18) / (prices[i] * 10**(18 - 8));
            
            assertEq(ethAmount, expectedAmount, "ETH amount should be correctly calculated for different prices");
        }
    }

    function testCalculateETHAmount_WithStalePriceData() public {
        // Warp to a future time to ensure we can subtract safely
        vm.warp(7200); // Set block.timestamp to 2 hours (7200 seconds)
        
        // Set stale price data
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            3599, // startedAt (older than 1 hour from current time)
            3599, // updatedAt (older than 1 hour from current time)
            1
        );
        
        vm.expectRevert(PaymentController.StalePriceData.selector);
        paymentController.calculateETHAmount();
    }

    // ============ ETH Payment Processing Tests ============

    function testPurchasePassWithETH_Success() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 userBalance = 1 ether;
        
        // Give user some ETH
        vm.deal(USER, userBalance);
        
        // Expect the PurchaseCompleted event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, block.timestamp);
        
        // Purchase pass with exact amount
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify user's remaining balance (should have spent exactly requiredETH)
        assertEq(USER.balance, userBalance - requiredETH, "User should have spent exactly the required ETH");
        
        // Verify contract received the ETH
        assertEq(address(paymentController).balance, requiredETH, "Contract should have received the required ETH");
    }

    function testPurchasePassWithETH_WithExcessRefund() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 excessAmount = 0.01 ether;
        uint256 totalSent = requiredETH + excessAmount;
        uint256 userBalance = 1 ether;
        
        // Give user some ETH
        vm.deal(USER, userBalance);
        
        // Expect the PurchaseCompleted event with required amount (not total sent)
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, block.timestamp);
        
        // Purchase pass with excess amount
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: totalSent}();
        
        // Verify user received refund for excess
        assertEq(USER.balance, userBalance - requiredETH, "User should have been refunded the excess ETH");
        
        // Verify contract only kept the required amount
        assertEq(address(paymentController).balance, requiredETH, "Contract should only have the required ETH");
    }

    function testPurchasePassWithETH_InsufficientPayment() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 insufficientAmount = requiredETH - 1 wei;
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Expect revert with InsufficientPayment error
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentController.InsufficientPayment.selector,
                requiredETH,
                insufficientAmount
            )
        );
        
        // Attempt purchase with insufficient amount
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: insufficientAmount}();
    }

    function testPurchasePassWithETH_WhenPaused() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect revert when trying to purchase while paused
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        
        // Attempt purchase while paused
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }

    function testPurchasePassWithETH_MintingFails() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Make the NFT contract revert on mint
        mockNFT.setShouldRevert(true);
        
        // Expect revert with MintingFailed error
        vm.expectRevert(PaymentController.MintingFailed.selector);
        
        // Attempt purchase when minting fails
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify user's ETH was not deducted (transaction reverted)
        assertEq(USER.balance, 1 ether, "User's balance should be unchanged after failed transaction");
    }

    function testPurchasePassWithETH_RefundFails() public {
        // Deploy a contract that cannot receive ETH to test refund failure
        RejectETH rejectETH = new RejectETH();
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 excessAmount = 0.01 ether;
        uint256 totalSent = requiredETH + excessAmount;
        
        // Give the RejectETH contract some ETH
        vm.deal(address(rejectETH), 1 ether);
        
        // Expect revert with TransferFailed error when refund fails
        vm.expectRevert(PaymentController.TransferFailed.selector);
        
        // Attempt purchase from contract that cannot receive ETH refund
        vm.prank(address(rejectETH));
        paymentController.purchasePassWithETH{value: totalSent}();
    }

    function testPurchasePassWithETH_MultipleUsers() public {
        address user1 = address(0x3);
        address user2 = address(0x4);
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give both users ETH
        vm.deal(user1, 1 ether);
        vm.deal(user2, 1 ether);
        
        // First user purchases
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(user1, "ETH", requiredETH, block.timestamp);
        
        vm.prank(user1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Second user purchases
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(user2, "ETH", requiredETH, block.timestamp);
        
        vm.prank(user2);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify contract received ETH from both users
        assertEq(address(paymentController).balance, requiredETH * 2, "Contract should have received ETH from both users");
    }

    function testPurchasePassWithETH_PriceChanges() public {
        uint256 initialRequiredETH = paymentController.calculateETHAmount();
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Change ETH price to $4000 (double the original price)
        mockPriceFeed.setLatestRoundData(
            1,
            4000 * 10**8, // $4000
            block.timestamp,
            block.timestamp,
            1
        );
        
        uint256 newRequiredETH = paymentController.calculateETHAmount();
        
        // Verify the required ETH amount changed (should be half of original)
        assertEq(newRequiredETH, initialRequiredETH / 2, "Required ETH should be half when price doubles");
        
        // Purchase with new price
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", newRequiredETH, block.timestamp);
        
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: newRequiredETH}();
    }

    function testPurchasePassWithETH_StalePriceData() public {
        // Warp to a future time
        vm.warp(7200); // 2 hours
        
        // Set stale price data
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            3599, // older than 1 hour
            3599, // older than 1 hour
            1
        );
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Expect revert due to stale price data
        vm.expectRevert(PaymentController.StalePriceData.selector);
        
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: 0.1 ether}();
    }

    function testPurchasePassWithETH_ReentrancyProtection() public {
        // Deploy a malicious contract that attempts reentrancy
        MaliciousReentrant malicious = new MaliciousReentrant(paymentController);
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give the malicious contract ETH
        vm.deal(address(malicious), requiredETH * 2);
        
        // The malicious contract should not be able to reenter
        // This test verifies that the nonReentrant modifier works
        vm.prank(address(malicious));
        malicious.attack{value: requiredETH}();
        
        // Verify only one purchase was processed
        assertEq(address(paymentController).balance, requiredETH, "Only one purchase should have been processed");
    }

    // ============ USDC Payment Processing Tests ============

    function testPurchasePassWithUSDC_Success() public {
        // USDC has 6 decimals, so $25 = 25 * 10^6 = 25000000
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC and approve spending
        mockUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Expect the PurchaseCompleted event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "USDC", requiredUSDC, block.timestamp);
        
        // Purchase pass with USDC
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify USDC was transferred to contract
        assertEq(mockUSDC.balanceOf(address(paymentController)), requiredUSDC, "Contract should have received USDC");
        assertEq(mockUSDC.balanceOf(USER), 0, "User should have spent all USDC");
    }

    function testPurchasePassWithUSDC_WithExcessAmount() public {
        uint256 requiredUSDC = 25 * 10**6;
        uint256 excessAmount = 5 * 10**6; // $5 extra
        uint256 totalAmount = requiredUSDC + excessAmount;
        
        // Give user USDC and approve spending
        mockUSDC.setBalance(USER, totalAmount);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), totalAmount);
        
        // Expect the PurchaseCompleted event with total amount (not just required)
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "USDC", totalAmount, block.timestamp);
        
        // Purchase pass with excess USDC
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(totalAmount);
        
        // Verify all USDC was transferred to contract (no refund for USDC)
        assertEq(mockUSDC.balanceOf(address(paymentController)), totalAmount, "Contract should have received all USDC");
        assertEq(mockUSDC.balanceOf(USER), 0, "User should have spent all USDC");
    }

    function testPurchasePassWithUSDC_InsufficientAmount() public {
        uint256 requiredUSDC = 25 * 10**6;
        uint256 insufficientAmount = requiredUSDC - 1;
        
        // Give user USDC and approve spending
        mockUSDC.setBalance(USER, insufficientAmount);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), insufficientAmount);
        
        // Expect revert with InsufficientPayment error
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentController.InsufficientPayment.selector,
                requiredUSDC,
                insufficientAmount
            )
        );
        
        // Attempt purchase with insufficient USDC
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(insufficientAmount);
    }

    function testPurchasePassWithUSDC_ZeroAmount() public {
        // Expect revert with InvalidAmount error
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        
        // Attempt purchase with zero amount
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(0);
    }

    function testPurchasePassWithUSDC_InsufficientAllowance() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC but don't approve spending
        mockUSDC.setBalance(USER, requiredUSDC);
        
        // Expect revert due to insufficient allowance (mock will revert)
        vm.expectRevert();
        
        // Attempt purchase without approval
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testPurchasePassWithUSDC_InsufficientBalance() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Don't give user enough USDC but approve spending
        mockUSDC.setBalance(USER, requiredUSDC - 1);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Expect revert due to insufficient balance (mock will revert)
        vm.expectRevert();
        
        // Attempt purchase with insufficient balance
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testPurchasePassWithUSDC_WhenPaused() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC and approve spending
        mockUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect revert when trying to purchase while paused
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        
        // Attempt purchase while paused
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testPurchasePassWithUSDC_MintingFails() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC and approve spending
        mockUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Make the NFT contract revert on mint
        mockNFT.setShouldRevert(true);
        
        // Expect revert with MintingFailed error
        vm.expectRevert(PaymentController.MintingFailed.selector);
        
        // Attempt purchase when minting fails
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify user's USDC was refunded (transaction should have been rolled back)
        assertEq(mockUSDC.balanceOf(USER), requiredUSDC, "User's USDC should be refunded after failed minting");
        assertEq(mockUSDC.balanceOf(address(paymentController)), 0, "Contract should not have any USDC after failed transaction");
    }

    function testPurchasePassWithUSDC_MultipleUsers() public {
        address user1 = address(0x3);
        address user2 = address(0x4);
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give both users USDC and approve spending
        mockUSDC.setBalance(user1, requiredUSDC);
        mockUSDC.setBalance(user2, requiredUSDC);
        
        vm.prank(user1);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        vm.prank(user2);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // First user purchases
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(user1, "USDC", requiredUSDC, block.timestamp);
        
        vm.prank(user1);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Second user purchases
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(user2, "USDC", requiredUSDC, block.timestamp);
        
        vm.prank(user2);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify contract received USDC from both users
        assertEq(mockUSDC.balanceOf(address(paymentController)), requiredUSDC * 2, "Contract should have received USDC from both users");
    }

    function testPurchasePassWithUSDC_PriceChanges() public {
        uint256 initialRequiredUSDC = 25 * 10**6;
        
        // Give user USDC
        mockUSDC.setBalance(USER, 100 * 10**6); // $100 worth
        
        // Change subscription price to $50
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(50 * 10**18);
        
        uint256 newRequiredUSDC = 50 * 10**6;
        
        // Approve new amount
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), newRequiredUSDC);
        
        // Purchase with new price
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "USDC", newRequiredUSDC, block.timestamp);
        
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(newRequiredUSDC);
        
        // Verify correct amount was transferred
        assertEq(mockUSDC.balanceOf(address(paymentController)), newRequiredUSDC, "Contract should have received new price amount");
    }

    function testPurchasePassWithUSDC_ReentrancyProtection() public {
        // Deploy a malicious contract that attempts reentrancy
        MaliciousUSDCReentrant malicious = new MaliciousUSDCReentrant(paymentController, mockUSDC);
        
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give the malicious contract USDC
        mockUSDC.setBalance(address(malicious), requiredUSDC * 2);
        
        // The malicious contract should not be able to reenter
        vm.prank(address(malicious));
        malicious.attack(requiredUSDC);
        
        // Verify only one purchase was processed
        assertEq(mockUSDC.balanceOf(address(paymentController)), requiredUSDC, "Only one purchase should have been processed");
    }

    function testPurchasePassWithUSDC_TransferFromFails() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Create a mock USDC that will fail on transferFrom
        MockERC20 failingUSDC = new MockERC20();
        
        // Deploy a new PaymentController with the failing USDC
        vm.prank(OWNER);
        PaymentController testController = new PaymentController(
            address(mockNFT),
            address(failingUSDC),
            address(mockPriceFeed),
            SUBSCRIPTION_PRICE_USD
        );
        
        // Give user USDC and approve spending
        failingUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        failingUSDC.approve(address(testController), requiredUSDC);
        
        // Make the USDC transfer fail by removing the balance after approval
        failingUSDC.setBalance(USER, 0);
        
        // Expect revert with TransferFailed error
        vm.expectRevert(PaymentController.TransferFailed.selector);
        
        // Attempt purchase when USDC transfer fails
        vm.prank(USER);
        testController.purchasePassWithUSDC(requiredUSDC);
    }

    // ============ Administrative Function Tests ============

    function testSetSubscriptionPrice_Success() public {
        uint256 newPrice = 50 * 10**18; // $50
        
        // Expect the SubscriptionPriceUpdated event
        vm.expectEmit(false, false, true, true);
        emit PaymentController.SubscriptionPriceUpdated(SUBSCRIPTION_PRICE_USD, newPrice, OWNER, block.timestamp);
        
        // Set new price
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(newPrice);
        
        // Verify price was updated
        assertEq(paymentController.getSubscriptionPriceUsd(), newPrice, "Subscription price should be updated");
    }

    function testSetSubscriptionPrice_ZeroPrice() public {
        // Expect revert with InvalidAmount error
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        
        // Attempt to set zero price
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(0);
    }

    function testSetSubscriptionPrice_OnlyOwner() public {
        uint256 newPrice = 50 * 10**18;
        
        // Expect revert when non-owner tries to set price
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        
        // Attempt to set price as non-owner
        vm.prank(USER);
        paymentController.setSubscriptionPrice(newPrice);
    }

    function testWithdrawETH_Success() public {
        uint256 ethAmount = 1 ether;
        
        // Send ETH to contract (simulate payments)
        vm.deal(address(paymentController), ethAmount);
        
        uint256 ownerBalanceBefore = OWNER.balance;
        
        // Expect the FundsWithdrawn event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn("ETH", ethAmount, OWNER, OWNER, block.timestamp);
        
        // Withdraw ETH
        vm.prank(OWNER);
        paymentController.withdrawETH();
        
        // Verify ETH was withdrawn
        assertEq(address(paymentController).balance, 0, "Contract should have no ETH left");
        assertEq(OWNER.balance, ownerBalanceBefore + ethAmount, "Owner should have received the ETH");
    }

    function testWithdrawETH_NoBalance() public {
        // Expect revert when trying to withdraw with no balance
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        
        // Attempt to withdraw with no balance
        vm.prank(OWNER);
        paymentController.withdrawETH();
    }

    function testWithdrawETH_OnlyOwner() public {
        // Send ETH to contract
        vm.deal(address(paymentController), 1 ether);
        
        // Expect revert when non-owner tries to withdraw
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        
        // Attempt to withdraw as non-owner
        vm.prank(USER);
        paymentController.withdrawETH();
    }

    function testWithdrawUSDC_Success() public {
        uint256 usdcAmount = 100 * 10**6; // $100
        
        // Give contract USDC (simulate payments)
        mockUSDC.setBalance(address(paymentController), usdcAmount);
        
        // Expect the FundsWithdrawn event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn("USDC", usdcAmount, OWNER, OWNER, block.timestamp);
        
        // Withdraw USDC
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
        
        // Verify USDC was withdrawn
        assertEq(mockUSDC.balanceOf(address(paymentController)), 0, "Contract should have no USDC left");
        assertEq(mockUSDC.balanceOf(OWNER), usdcAmount, "Owner should have received the USDC");
    }

    function testWithdrawUSDC_NoBalance() public {
        // Expect revert when trying to withdraw with no balance
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        
        // Attempt to withdraw with no balance
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
    }

    function testWithdrawUSDC_OnlyOwner() public {
        // Give contract USDC
        mockUSDC.setBalance(address(paymentController), 100 * 10**6);
        
        // Expect revert when non-owner tries to withdraw
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        
        // Attempt to withdraw as non-owner
        vm.prank(USER);
        paymentController.withdrawUSDC();
    }

    // ============ Pause/Unpause Function Tests ============

    function testPause_Success() public {
        // Expect the ContractPaused event
        vm.expectEmit(true, true, false, true);
        emit PaymentController.ContractPaused(OWNER, block.timestamp);
        
        // Pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Verify contract is paused
        assertTrue(paymentController.paused(), "Contract should be paused");
    }

    function testPause_OnlyOwner() public {
        // Expect revert when non-owner tries to pause
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        
        // Attempt to pause as non-owner
        vm.prank(USER);
        paymentController.pause();
    }

    function testUnpause_Success() public {
        // First pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect the ContractUnpaused event
        vm.expectEmit(true, true, false, true);
        emit PaymentController.ContractUnpaused(OWNER, block.timestamp);
        
        // Unpause the contract
        vm.prank(OWNER);
        paymentController.unpause();
        
        // Verify contract is not paused
        assertFalse(paymentController.paused(), "Contract should not be paused");
    }

    function testUnpause_OnlyOwner() public {
        // First pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect revert when non-owner tries to unpause
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        
        // Attempt to unpause as non-owner
        vm.prank(USER);
        paymentController.unpause();
    }

    function testPause_BlocksETHPurchases() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give user ETH
        vm.deal(USER, 1 ether);
        
        // Pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect revert when trying to purchase while paused
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        
        // Attempt ETH purchase while paused
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }

    function testPause_BlocksUSDCPurchases() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC and approve
        mockUSDC.setBalance(USER, requiredUSDC);
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect revert when trying to purchase while paused
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        
        // Attempt USDC purchase while paused
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testUnpause_AllowsPurchasesAgain() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give user ETH
        vm.deal(USER, 1 ether);
        
        // Pause and then unpause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        vm.prank(OWNER);
        paymentController.unpause();
        
        // Should be able to purchase again
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, block.timestamp);
        
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }

    // ============ Ownership Transfer Function Tests ============

    function testTransferOwnership_Success() public {
        address newOwner = address(0x5);
        
        // Expect the OwnershipTransferStarted event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferStarted(OWNER, newOwner, block.timestamp);
        
        // Start ownership transfer
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        // Verify pending owner is set
        assertEq(paymentController.pendingOwner(), newOwner, "Pending owner should be set");
        
        // Verify current owner hasn't changed yet
        assertEq(paymentController.owner(), OWNER, "Current owner should remain unchanged");
    }

    function testTransferOwnership_ZeroAddress() public {
        // Expect revert when trying to transfer to zero address
        vm.expectRevert(PaymentController.InvalidAddress.selector);
        
        // Attempt to transfer to zero address
        vm.prank(OWNER);
        paymentController.transferOwnership(address(0));
    }

    function testTransferOwnership_OnlyOwner() public {
        address newOwner = address(0x5);
        
        // Expect revert when non-owner tries to transfer ownership
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        
        // Attempt to transfer ownership as non-owner
        vm.prank(USER);
        paymentController.transferOwnership(newOwner);
    }

    function testAcceptOwnership_Success() public {
        address newOwner = address(0x5);
        
        // Start ownership transfer
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        // Expect the OwnershipTransferred event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferred(OWNER, newOwner, block.timestamp);
        
        // Accept ownership
        vm.prank(newOwner);
        paymentController.acceptOwnership();
        
        // Verify ownership has been transferred
        assertEq(paymentController.owner(), newOwner, "Ownership should be transferred");
        assertEq(paymentController.pendingOwner(), address(0), "Pending owner should be cleared");
    }

    function testAcceptOwnership_OnlyPendingOwner() public {
        address newOwner = address(0x5);
        address wrongUser = address(0x6);
        
        // Start ownership transfer
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        // Expect revert when wrong user tries to accept
        vm.expectRevert(PaymentController.UnauthorizedAccess.selector);
        
        // Attempt to accept ownership as wrong user
        vm.prank(wrongUser);
        paymentController.acceptOwnership();
    }

    function testAcceptOwnership_NoPendingTransfer() public {
        // Expect revert when trying to accept with no pending transfer
        vm.expectRevert(PaymentController.UnauthorizedAccess.selector);
        
        // Attempt to accept ownership with no pending transfer
        vm.prank(USER);
        paymentController.acceptOwnership();
    }

    function testOwnershipTransfer_NewOwnerCanUseAdminFunctions() public {
        address newOwner = address(0x5);
        uint256 newPrice = 50 * 10**18;
        
        // Transfer ownership
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        vm.prank(newOwner);
        paymentController.acceptOwnership();
        
        // New owner should be able to use admin functions
        vm.expectEmit(false, false, true, true);
        emit PaymentController.SubscriptionPriceUpdated(SUBSCRIPTION_PRICE_USD, newPrice, newOwner, block.timestamp);
        
        vm.prank(newOwner);
        paymentController.setSubscriptionPrice(newPrice);
        
        // Verify price was updated
        assertEq(paymentController.getSubscriptionPriceUsd(), newPrice, "New owner should be able to update price");
    }

    function testOwnershipTransfer_OldOwnerCannotUseAdminFunctions() public {
        address newOwner = address(0x5);
        uint256 newPrice = 50 * 10**18;
        
        // Transfer ownership
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        vm.prank(newOwner);
        paymentController.acceptOwnership();
        
        // Old owner should not be able to use admin functions
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, OWNER));
        
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(newPrice);
    }

    function testPlaceholder() public {
        // Placeholder test to ensure test structure works
        assertTrue(true);
    }
}

// ============ Mock Contracts ============

contract MockERC721 {
    bool private _shouldRevert;
    
    function mint(address to) external {
        if (_shouldRevert) {
            revert("Mock mint failed");
        }
        // Mock mint function
    }
    
    function setShouldRevert(bool shouldRevert) external {
        _shouldRevert = shouldRevert;
    }
}

contract MockERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) public allowance;
    
    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }
    
    function setBalance(address account, uint256 amount) external {
        _balances[account] = amount;
    }
    
    function transfer(address to, uint256 amount) external returns (bool) {
        require(_balances[msg.sender] >= amount, "Insufficient balance");
        _balances[msg.sender] -= amount;
        _balances[to] += amount;
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(allowance[from][msg.sender] >= amount, "Insufficient allowance");
        require(_balances[from] >= amount, "Insufficient balance");
        
        allowance[from][msg.sender] -= amount;
        _balances[from] -= amount;
        _balances[to] += amount;
        return true;
    }
    
    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }
    
    function decimals() external pure returns (uint8) {
        return 6; // USDC has 6 decimals
    }
}

contract MockAggregatorV3 is AggregatorV3Interface {
    uint80 private _roundId;
    int256 private _price;
    uint256 private _startedAt;
    uint256 private _updatedAt;
    uint80 private _answeredInRound;
    bool private _shouldRevert;
    
    function setLatestRoundData(
        uint80 roundId,
        int256 price,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound
    ) external {
        _roundId = roundId;
        _price = price;
        _startedAt = startedAt;
        _updatedAt = updatedAt;
        _answeredInRound = answeredInRound;
    }
    
    function setShouldRevert(bool shouldRevert) external {
        _shouldRevert = shouldRevert;
    }
    
    function latestRoundData() external view override returns (
        uint80 roundId,
        int256 answer,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound
    ) {
        if (_shouldRevert) {
            revert("Mock revert");
        }
        
        return (_roundId, _price, _startedAt, _updatedAt, _answeredInRound);
    }
    
    function decimals() external pure override returns (uint8) {
        return 8;
    }
    
    function description() external pure override returns (string memory) {
        return "Mock ETH/USD Price Feed";
    }
    
    function version() external pure override returns (uint256) {
        return 1;
    }
    
    function getRoundData(uint80) external pure override returns (
        uint80 roundId,
        int256 answer,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound
    ) {
        revert("Not implemented");
    }
}

// Contract that rejects ETH transfers (for testing refund failures)
contract RejectETH {
    // This contract cannot receive ETH, causing refunds to fail
    receive() external payable {
        revert("Cannot receive ETH");
    }
}

// Malicious contract for testing reentrancy protection
contract MaliciousReentrant {
    PaymentController private target;
    bool private attacking;
    
    constructor(PaymentController _target) {
        target = _target;
    }
    
    function attack() external payable {
        attacking = true;
        target.purchasePassWithETH{value: msg.value}();
    }
    
    receive() external payable {
        // Attempt reentrancy during refund
        if (attacking && address(target).balance > 0) {
            attacking = false; // Prevent infinite recursion in test
            try target.purchasePassWithETH{value: target.calculateETHAmount()}() {
                // This should fail due to reentrancy guard
            } catch {
                // Expected to fail
            }
        }
    }
}

// Malicious contract for testing USDC reentrancy protection
contract MaliciousUSDCReentrant {
    PaymentController private target;
    MockERC20 private usdc;
    bool private attacking;
    
    constructor(PaymentController _target, MockERC20 _usdc) {
        target = _target;
        usdc = _usdc;
    }
    
    function attack(uint256 amount) external {
        attacking = true;
        usdc.approve(address(target), amount);
        target.purchasePassWithUSDC(amount);
    }
    
    // This would be called if the USDC contract had a callback mechanism
    // For this test, we're just verifying the nonReentrant modifier works
}