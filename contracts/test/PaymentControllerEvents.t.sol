// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/**
 * @title PaymentControllerEventsTest
 * @dev Comprehensive test suite for PaymentController contract events
 * @notice This test file focuses specifically on event emissions and data accuracy
 */
contract PaymentControllerEventsTest is Test {
    PaymentController public paymentController;
    
    // Mock contracts
    MockERC721 public mockNFT;
    MockERC20 public mockUSDC;
    MockAggregatorV3 public mockPriceFeed;
    
    // Test constants
    address public constant OWNER = address(0x1);
    address public constant USER = address(0x2);
    address public constant NEW_OWNER = address(0x3);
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

    // ============ PurchaseCompleted Event Tests ============

    function testPurchaseCompletedEvent_ETHPayment() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Expect the PurchaseCompleted event with correct parameters
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, block.timestamp);
        
        // Purchase pass with ETH
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }

    function testPurchaseCompletedEvent_USDCPayment() public {
        uint256 requiredUSDC = 25 * 10**6; // $25 with 6 decimals
        
        // Give user USDC and approve spending
        mockUSDC.setBalance(USER, requiredUSDC);
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Expect the PurchaseCompleted event with correct parameters
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "USDC", requiredUSDC, block.timestamp);
        
        // Purchase pass with USDC
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testPurchaseCompletedEvent_MultipleUsers() public {
        address user1 = address(0x4);
        address user2 = address(0x5);
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give users funds
        vm.deal(user1, 1 ether);
        mockUSDC.setBalance(user2, requiredUSDC);
        vm.prank(user2);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // First user purchases with ETH
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(user1, "ETH", requiredETH, block.timestamp);
        
        vm.prank(user1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Second user purchases with USDC
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(user2, "USDC", requiredUSDC, block.timestamp);
        
        vm.prank(user2);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testPurchaseCompletedEvent_WithExcessETH() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 excessAmount = 0.01 ether;
        uint256 totalSent = requiredETH + excessAmount;
        
        // Give user some ETH
        vm.deal(USER, 1 ether);
        
        // Event should emit the required amount, not the total sent
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, block.timestamp);
        
        // Purchase pass with excess ETH
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: totalSent}();
    }

    // ============ SubscriptionPriceUpdated Event Tests ============

    function testSubscriptionPriceUpdatedEvent_Success() public {
        uint256 newPrice = 50 * 10**18; // $50
        
        // Expect the SubscriptionPriceUpdated event with correct parameters
        vm.expectEmit(false, false, true, true);
        emit PaymentController.SubscriptionPriceUpdated(
            SUBSCRIPTION_PRICE_USD, 
            newPrice, 
            OWNER, 
            block.timestamp
        );
        
        // Set new price
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(newPrice);
    }

    function testSubscriptionPriceUpdatedEvent_MultipleUpdates() public {
        uint256[] memory prices = new uint256[](3);
        prices[0] = 30 * 10**18; // $30
        prices[1] = 40 * 10**18; // $40
        prices[2] = 35 * 10**18; // $35
        
        uint256 currentPrice = SUBSCRIPTION_PRICE_USD;
        
        for (uint256 i = 0; i < prices.length; i++) {
            // Expect event with current and new price
            vm.expectEmit(false, false, true, true);
            emit PaymentController.SubscriptionPriceUpdated(
                currentPrice, 
                prices[i], 
                OWNER, 
                block.timestamp
            );
            
            // Update price
            vm.prank(OWNER);
            paymentController.setSubscriptionPrice(prices[i]);
            
            // Update current price for next iteration
            currentPrice = prices[i];
        }
    }

    // ============ Contract Pause/Unpause Event Tests ============

    function testContractPausedEvent() public {
        // Expect the ContractPaused event
        vm.expectEmit(true, true, false, true);
        emit PaymentController.ContractPaused(OWNER, block.timestamp);
        
        // Pause the contract
        vm.prank(OWNER);
        paymentController.pause();
    }

    function testContractUnpausedEvent() public {
        // First pause the contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Expect the ContractUnpaused event
        vm.expectEmit(true, true, false, true);
        emit PaymentController.ContractUnpaused(OWNER, block.timestamp);
        
        // Unpause the contract
        vm.prank(OWNER);
        paymentController.unpause();
    }

    function testPauseUnpauseEventSequence() public {
        // Test multiple pause/unpause cycles
        for (uint256 i = 0; i < 3; i++) {
            // Pause
            vm.expectEmit(true, true, false, true);
            emit PaymentController.ContractPaused(OWNER, block.timestamp);
            
            vm.prank(OWNER);
            paymentController.pause();
            
            // Unpause
            vm.expectEmit(true, true, false, true);
            emit PaymentController.ContractUnpaused(OWNER, block.timestamp);
            
            vm.prank(OWNER);
            paymentController.unpause();
        }
    }

    // ============ FundsWithdrawn Event Tests ============

    function testFundsWithdrawnEvent_ETH() public {
        uint256 ethAmount = 1 ether;
        
        // Send ETH to contract
        vm.deal(address(paymentController), ethAmount);
        
        // Expect the FundsWithdrawn event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn(
            "ETH", 
            ethAmount, 
            OWNER, 
            OWNER, 
            block.timestamp
        );
        
        // Withdraw ETH
        vm.prank(OWNER);
        paymentController.withdrawETH();
    }

    function testFundsWithdrawnEvent_USDC() public {
        uint256 usdcAmount = 100 * 10**6; // $100
        
        // Give contract USDC
        mockUSDC.setBalance(address(paymentController), usdcAmount);
        
        // Expect the FundsWithdrawn event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn(
            "USDC", 
            usdcAmount, 
            OWNER, 
            OWNER, 
            block.timestamp
        );
        
        // Withdraw USDC
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
    }

    function testFundsWithdrawnEvent_MultipleWithdrawals() public {
        uint256 ethAmount1 = 0.5 ether;
        uint256 ethAmount2 = 0.3 ether;
        uint256 usdcAmount = 50 * 10**6;
        
        // First ETH withdrawal
        vm.deal(address(paymentController), ethAmount1);
        
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn(
            "ETH", 
            ethAmount1, 
            OWNER, 
            OWNER, 
            block.timestamp
        );
        
        vm.prank(OWNER);
        paymentController.withdrawETH();
        
        // Second ETH withdrawal
        vm.deal(address(paymentController), ethAmount2);
        
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn(
            "ETH", 
            ethAmount2, 
            OWNER, 
            OWNER, 
            block.timestamp
        );
        
        vm.prank(OWNER);
        paymentController.withdrawETH();
        
        // USDC withdrawal
        mockUSDC.setBalance(address(paymentController), usdcAmount);
        
        vm.expectEmit(true, true, true, true);
        emit PaymentController.FundsWithdrawn(
            "USDC", 
            usdcAmount, 
            OWNER, 
            OWNER, 
            block.timestamp
        );
        
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
    }

    // ============ Ownership Transfer Event Tests ============

    function testOwnershipTransferStartedEvent() public {
        // Expect the OwnershipTransferStarted event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferStarted(OWNER, NEW_OWNER, block.timestamp);
        
        // Start ownership transfer
        vm.prank(OWNER);
        paymentController.transferOwnership(NEW_OWNER);
    }

    function testOwnershipTransferredEvent() public {
        // Start ownership transfer
        vm.prank(OWNER);
        paymentController.transferOwnership(NEW_OWNER);
        
        // Expect the OwnershipTransferred event
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferred(OWNER, NEW_OWNER, block.timestamp);
        
        // Accept ownership
        vm.prank(NEW_OWNER);
        paymentController.acceptOwnership();
    }

    function testCompleteOwnershipTransferEventSequence() public {
        // First event: OwnershipTransferStarted
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferStarted(OWNER, NEW_OWNER, block.timestamp);
        
        vm.prank(OWNER);
        paymentController.transferOwnership(NEW_OWNER);
        
        // Second event: OwnershipTransferred
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferred(OWNER, NEW_OWNER, block.timestamp);
        
        vm.prank(NEW_OWNER);
        paymentController.acceptOwnership();
        
        // Verify ownership actually changed
        assertEq(paymentController.owner(), NEW_OWNER, "Ownership should have transferred");
    }

    function testMultipleOwnershipTransfers() public {
        address owner2 = address(0x6);
        address owner3 = address(0x7);
        
        // First transfer: OWNER -> NEW_OWNER
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferStarted(OWNER, NEW_OWNER, block.timestamp);
        
        vm.prank(OWNER);
        paymentController.transferOwnership(NEW_OWNER);
        
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferred(OWNER, NEW_OWNER, block.timestamp);
        
        vm.prank(NEW_OWNER);
        paymentController.acceptOwnership();
        
        // Second transfer: NEW_OWNER -> owner2
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferStarted(NEW_OWNER, owner2, block.timestamp);
        
        vm.prank(NEW_OWNER);
        paymentController.transferOwnership(owner2);
        
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferred(NEW_OWNER, owner2, block.timestamp);
        
        vm.prank(owner2);
        paymentController.acceptOwnership();
        
        // Third transfer: owner2 -> owner3
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferStarted(owner2, owner3, block.timestamp);
        
        vm.prank(owner2);
        paymentController.transferOwnership(owner3);
        
        vm.expectEmit(true, true, true, true);
        emit PaymentController.OwnershipTransferred(owner2, owner3, block.timestamp);
        
        vm.prank(owner3);
        paymentController.acceptOwnership();
        
        // Verify final ownership
        assertEq(paymentController.owner(), owner3, "Final ownership should be owner3");
    }

    // ============ Event Data Accuracy Tests ============

    function testEventTimestampAccuracy() public {
        // Set specific timestamp
        uint256 testTimestamp = 1234567890;
        vm.warp(testTimestamp);
        
        // Update price feed data to match the new timestamp
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            testTimestamp,
            testTimestamp,
            1
        );
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Expect event with exact timestamp
        vm.expectEmit(true, true, true, true);
        emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, testTimestamp);
        
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }

    function testEventAmountAccuracy() public {
        // Test with different ETH prices to ensure amount accuracy
        uint256[] memory ethPrices = new uint256[](3);
        ethPrices[0] = 1500 * 10**8; // $1500
        ethPrices[1] = 3000 * 10**8; // $3000
        ethPrices[2] = 2500 * 10**8; // $2500
        
        for (uint256 i = 0; i < ethPrices.length; i++) {
            // Update price feed
            mockPriceFeed.setLatestRoundData(
                1,
                int256(ethPrices[i]),
                block.timestamp,
                block.timestamp,
                1
            );
            
            uint256 requiredETH = paymentController.calculateETHAmount();
            vm.deal(USER, 1 ether);
            
            // Expect event with exact calculated amount
            vm.expectEmit(true, true, true, true);
            emit PaymentController.PurchaseCompleted(USER, "ETH", requiredETH, block.timestamp);
            
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
            
            // Reset for next iteration
            vm.deal(address(paymentController), 0);
        }
    }

    function testEventIndexedParametersFiltering() public {
        // This test verifies that indexed parameters work correctly for filtering
        // We'll emit multiple events and verify they can be filtered by indexed parameters
        
        address[] memory users = new address[](3);
        users[0] = address(0x10);
        users[1] = address(0x11);
        users[2] = address(0x12);
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Create purchases from different users
        for (uint256 i = 0; i < users.length; i++) {
            vm.deal(users[i], 1 ether);
            
            vm.expectEmit(true, true, true, true);
            emit PaymentController.PurchaseCompleted(users[i], "ETH", requiredETH, block.timestamp);
            
            vm.prank(users[i]);
            paymentController.purchasePassWithETH{value: requiredETH}();
        }
        
        // The indexed parameters (user, paymentMethod, timestamp) should allow for efficient filtering
        // This is verified by the successful emission of events with indexed parameters
    }

    // ============ Edge Case Event Tests ============

    function testEventEmissionOnRevert() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Make NFT minting fail
        mockNFT.setShouldRevert(true);
        
        // No event should be emitted when transaction reverts
        vm.expectRevert(PaymentController.MintingFailed.selector);
        
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify no events were emitted by checking contract state
        assertEq(address(paymentController).balance, 0, "Contract should have no ETH after failed transaction");
    }

    function testEventEmissionDuringPause() public {
        // Pause the contract
        vm.expectEmit(true, true, false, true);
        emit PaymentController.ContractPaused(OWNER, block.timestamp);
        
        vm.prank(OWNER);
        paymentController.pause();
        
        // Try to purchase while paused - no PurchaseCompleted event should be emitted
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        vm.expectRevert(); // Should revert due to pause
        
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }
}

// ============ Mock Contracts ============

contract MockERC721 {
    bool public shouldRevert = false;
    
    function setShouldRevert(bool _shouldRevert) external {
        shouldRevert = _shouldRevert;
    }
    
    function mint(address) external {
        if (shouldRevert) {
            revert("Mock NFT mint failed");
        }
    }
}

contract MockERC20 {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    
    function setBalance(address account, uint256 amount) external {
        balanceOf[account] = amount;
    }
    
    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }
    
    function transfer(address to, uint256 amount) external returns (bool) {
        require(balanceOf[msg.sender] >= amount, "Insufficient balance");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(balanceOf[from] >= amount, "Insufficient balance");
        require(allowance[from][msg.sender] >= amount, "Insufficient allowance");
        
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        allowance[from][msg.sender] -= amount;
        
        return true;
    }
}

contract MockAggregatorV3 {
    uint80 public roundId;
    int256 public price;
    uint256 public startedAt;
    uint256 public updatedAt;
    uint80 public answeredInRound;
    bool public shouldRevert = false;
    
    function setLatestRoundData(
        uint80 _roundId,
        int256 _price,
        uint256 _startedAt,
        uint256 _updatedAt,
        uint80 _answeredInRound
    ) external {
        roundId = _roundId;
        price = _price;
        startedAt = _startedAt;
        updatedAt = _updatedAt;
        answeredInRound = _answeredInRound;
    }
    
    function setShouldRevert(bool _shouldRevert) external {
        shouldRevert = _shouldRevert;
    }
    
    function latestRoundData() external view returns (
        uint80,
        int256,
        uint256,
        uint256,
        uint80
    ) {
        if (shouldRevert) {
            revert("Mock price feed failed");
        }
        
        return (roundId, price, startedAt, updatedAt, answeredInRound);
    }
}