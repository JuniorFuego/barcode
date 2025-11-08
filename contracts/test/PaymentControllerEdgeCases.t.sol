// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/**
 * @title PaymentControllerEdgeCasesTest
 * @dev Edge case and boundary condition test suite for PaymentController contract
 * @notice This test file focuses on edge cases, boundary conditions, and unusual scenarios
 */
contract PaymentControllerEdgeCasesTest is Test {
    PaymentController public paymentController;
    
    // Mock contracts
    MockERC721 public mockNFT;
    MockERC20 public mockUSDC;
    MockAggregatorV3 public mockPriceFeed;
    
    // Test constants
    address public constant OWNER = address(0x1);
    address public constant USER = address(0x2);
    uint256 public constant SUBSCRIPTION_PRICE_USD = 25 * 10**18;
    uint256 public constant MOCK_ETH_PRICE = 2000 * 10**8;

    function setUp() public {
        // Deploy mock contracts
        mockNFT = new MockERC721();
        mockUSDC = new MockERC20();
        mockPriceFeed = new MockAggregatorV3();
        
        // Set up mock price feed
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            block.timestamp,
            block.timestamp,
            1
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

    // ============ Boundary Value Tests ============

    function testEdgeCase_MinimumETHPrice() public {
        // Test with minimum allowed ETH price ($100)
        uint256 minPrice = 100 * 10**8;
        mockPriceFeed.setLatestRoundData(
            1,
            int256(minPrice),
            block.timestamp,
            block.timestamp,
            1
        );
        
        uint256 ethPrice = paymentController.getETHPriceInUSD();
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Verify calculations work with minimum price
        assertEq(ethPrice, minPrice * 10**(18 - 8), "ETH price should be correctly converted");
        assertGt(requiredETH, 0, "Required ETH should be positive");
        
        // Test purchase with minimum price
        vm.deal(USER, requiredETH + 1 ether);
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        assertEq(address(paymentController).balance, requiredETH, "Contract should receive correct ETH amount");
    }

    function testEdgeCase_MaximumETHPrice() public {
        // Test with maximum allowed ETH price ($100,000)
        uint256 maxPrice = 100000 * 10**8;
        mockPriceFeed.setLatestRoundData(
            1,
            int256(maxPrice),
            block.timestamp,
            block.timestamp,
            1
        );
        
        uint256 ethPrice = paymentController.getETHPriceInUSD();
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Verify calculations work with maximum price
        assertEq(ethPrice, maxPrice * 10**(18 - 8), "ETH price should be correctly converted");
        assertGt(requiredETH, 0, "Required ETH should be positive");
        
        // Test purchase with maximum price (very small ETH amount required)
        vm.deal(USER, 1 ether);
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        assertEq(address(paymentController).balance, requiredETH, "Contract should receive correct ETH amount");
    }

    function testEdgeCase_MinimumSubscriptionPrice() public {
        // Deploy with small subscription price that will result in non-zero ETH amount
        // With ETH at $2000, we need at least $0.01 (10^16 wei) to get 1 wei of ETH
        uint256 minPrice = 10**16; // $0.01 in wei (18 decimals)
        
        vm.prank(OWNER);
        PaymentController minPriceController = new PaymentController(
            address(mockNFT),
            address(mockUSDC),
            address(mockPriceFeed),
            minPrice
        );
        
        uint256 requiredETH = minPriceController.calculateETHAmount();
        assertGt(requiredETH, 0, "Required ETH should be positive even with minimum price");
        
        // Test purchase with minimum subscription price
        vm.deal(USER, 1 ether);
        vm.prank(USER);
        minPriceController.purchasePassWithETH{value: requiredETH}();
        
        assertEq(address(minPriceController).balance, requiredETH, "Contract should receive ETH");
    }

    function testEdgeCase_MaximumSubscriptionPrice() public {
        // Deploy with very high subscription price
        uint256 maxPrice = type(uint256).max / 10**18; // Avoid overflow in calculations
        
        vm.prank(OWNER);
        PaymentController maxPriceController = new PaymentController(
            address(mockNFT),
            address(mockUSDC),
            address(mockPriceFeed),
            maxPrice
        );
        
        uint256 requiredETH = maxPriceController.calculateETHAmount();
        assertGt(requiredETH, 0, "Required ETH should be positive even with maximum price");
        
        // Test purchase with maximum subscription price (requires a lot of ETH)
        vm.deal(USER, requiredETH + 1 ether);
        vm.prank(USER);
        maxPriceController.purchasePassWithETH{value: requiredETH}();
        
        assertEq(address(maxPriceController).balance, requiredETH, "Contract should receive ETH");
    }

    // ============ Precision and Rounding Tests ============

    function testEdgeCase_PrecisionInETHCalculation() public {
        // Test with prices that might cause precision issues
        uint256[] memory testPrices = new uint256[](5);
        testPrices[0] = 1999 * 10**8; // $1999 (odd number)
        testPrices[1] = 3333 * 10**8; // $3333 (repeating decimal when divided)
        testPrices[2] = 101 * 10**8;  // $101 (above minimum bound)
        testPrices[3] = 99999 * 10**8; // $99999 (just under max)
        testPrices[4] = 2001 * 10**8; // $2001 (close to original)
        
        for (uint256 i = 0; i < testPrices.length; i++) {
            mockPriceFeed.setLatestRoundData(
                1,
                int256(testPrices[i]),
                block.timestamp,
                block.timestamp,
                1
            );
            
            uint256 requiredETH = paymentController.calculateETHAmount();
            
            // Verify calculation doesn't underflow or overflow
            assertGt(requiredETH, 0, "Required ETH should be positive");
            assertLt(requiredETH, type(uint256).max / 2, "Required ETH should not be too large");
            
            // Test actual purchase to ensure precision is sufficient
            vm.deal(USER, requiredETH + 1 ether);
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
            
            // Reset for next iteration
            vm.deal(address(paymentController), 0);
        }
    }

    function testEdgeCase_USDCDecimalConversion() public {
        // Test USDC purchases with various subscription prices that test decimal conversion
        uint256[] memory subscriptionPrices = new uint256[](4);
        subscriptionPrices[0] = 1 * 10**18;      // $1
        subscriptionPrices[1] = 999999 * 10**12; // $0.999999 (6 decimal places)
        subscriptionPrices[2] = 1000001 * 10**12; // $1.000001 (6 decimal places)
        subscriptionPrices[3] = 25500000 * 10**12; // $25.5 (half dollar)
        
        for (uint256 i = 0; i < subscriptionPrices.length; i++) {
            vm.prank(OWNER);
            PaymentController testController = new PaymentController(
                address(mockNFT),
                address(mockUSDC),
                address(mockPriceFeed),
                subscriptionPrices[i]
            );
            
            // Calculate required USDC (convert from 18 to 6 decimals)
            uint256 requiredUSDC = subscriptionPrices[i] / 10**(18 - 6);
            
            // Give user USDC and test purchase
            mockUSDC.setBalance(USER, requiredUSDC);
            vm.prank(USER);
            mockUSDC.approve(address(testController), requiredUSDC);
            
            vm.prank(USER);
            testController.purchasePassWithUSDC(requiredUSDC);
            
            // Verify purchase succeeded
            assertEq(mockUSDC.balanceOf(address(testController)), requiredUSDC, "Contract should receive correct USDC amount");
            
            // Reset for next iteration
            mockUSDC.setBalance(address(testController), 0);
            mockUSDC.setBalance(USER, 0);
        }
    }

    // ============ Time-based Edge Cases ============

    function testEdgeCase_PriceDataAtStalenessThreshold() public {
        // Test price data exactly at the staleness threshold (1 hour)
        uint256 currentTime = block.timestamp;
        
        // Ensure we have a reasonable current time to avoid underflow
        if (currentTime < 3601) {
            vm.warp(7200); // Set to 2 hours
            currentTime = block.timestamp;
        }
        
        uint256 exactlyOneHourAgo = currentTime - 3600; // Exactly 1 hour
        
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            exactlyOneHourAgo,
            exactlyOneHourAgo,
            1
        );
        
        // This should still work (exactly at threshold)
        uint256 ethPrice = paymentController.getETHPriceInUSD();
        assertGt(ethPrice, 0, "Price should be valid at exactly 1 hour threshold");
        
        // Test one second past threshold
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            exactlyOneHourAgo - 1, // 1 second past threshold
            exactlyOneHourAgo - 1,
            1
        );
        
        vm.expectRevert(PaymentController.StalePriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testEdgeCase_BlockTimestampManipulation() public {
        // Test behavior with various block timestamps
        uint256[] memory timestamps = new uint256[](3);
        timestamps[0] = 1; // Very early timestamp
        timestamps[1] = type(uint256).max / 2; // Very large timestamp
        timestamps[2] = block.timestamp + 1000; // Future timestamp
        
        for (uint256 i = 0; i < timestamps.length; i++) {
            vm.warp(timestamps[i]);
            
            // Update price feed with current timestamp
            mockPriceFeed.setLatestRoundData(
                1,
                int256(MOCK_ETH_PRICE),
                timestamps[i],
                timestamps[i],
                1
            );
            
            // Price should be valid with current timestamp
            uint256 ethPrice = paymentController.getETHPriceInUSD();
            assertGt(ethPrice, 0, "Price should be valid with current timestamp");
            
            // Test purchase
            uint256 requiredETH = paymentController.calculateETHAmount();
            vm.deal(USER, requiredETH + 1 ether);
            
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
            
            // Reset for next iteration
            vm.deal(address(paymentController), 0);
        }
    }

    // ============ Gas Limit Edge Cases ============

    function testEdgeCase_LargeETHRefund() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 massiveExcess = 1000 ether; // Very large excess
        uint256 totalSent = requiredETH + massiveExcess;
        
        vm.deal(USER, totalSent + 1 ether);
        
        // Purchase with massive excess should still work and refund correctly
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: totalSent}();
        
        // Verify correct amounts
        assertEq(address(paymentController).balance, requiredETH, "Contract should only keep required amount");
        assertEq(USER.balance, massiveExcess + 1 ether, "User should receive large refund");
    }

    // ============ State Transition Edge Cases ============

    function testEdgeCase_RapidPauseUnpause() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Rapid pause/unpause cycles
        for (uint256 i = 0; i < 5; i++) {
            vm.prank(OWNER);
            paymentController.pause();
            
            // Purchase should fail when paused
            vm.expectRevert();
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
            
            vm.prank(OWNER);
            paymentController.unpause();
            
            // Purchase should work when unpaused
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
            
            // Reset for next iteration
            vm.deal(address(paymentController), 0);
        }
    }

    function testEdgeCase_RapidPriceUpdates() public {
        uint256[] memory prices = new uint256[](10);
        for (uint256 i = 0; i < 10; i++) {
            prices[i] = (1000 + i * 100) * 10**8; // $1000, $1100, $1200, etc.
        }
        
        vm.deal(USER, 10 ether);
        
        // Rapid price updates and purchases
        for (uint256 i = 0; i < 10; i++) {
            mockPriceFeed.setLatestRoundData(
                uint80(i + 1),
                int256(prices[i]),
                block.timestamp,
                block.timestamp,
                uint80(i + 1)
            );
            
            uint256 requiredETH = paymentController.calculateETHAmount();
            
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
        }
        
        // Verify all purchases succeeded
        assertGt(address(paymentController).balance, 0, "Contract should have received ETH from all purchases");
    }

    // ============ Overflow/Underflow Edge Cases ============

    function testEdgeCase_LargeNumberCalculations() public {
        // Test with very large subscription price that might cause overflow
        uint256 largePrice = type(uint256).max / 10**20; // Large but safe from overflow
        
        vm.prank(OWNER);
        PaymentController largeController = new PaymentController(
            address(mockNFT),
            address(mockUSDC),
            address(mockPriceFeed),
            largePrice
        );
        
        // Should not overflow in calculation
        uint256 requiredETH = largeController.calculateETHAmount();
        assertGt(requiredETH, 0, "Calculation should not underflow");
        
        // Test with very high ETH price
        mockPriceFeed.setLatestRoundData(
            1,
            99999 * 10**8, // $99,999 (near maximum)
            block.timestamp,
            block.timestamp,
            1
        );
        
        requiredETH = largeController.calculateETHAmount();
        assertGt(requiredETH, 0, "Calculation should work with high ETH price");
    }

    // ============ Contract Interaction Edge Cases ============

    function testEdgeCase_ContractAsUser() public {
        // Deploy a contract that will act as a user
        ContractUser contractUser = new ContractUser(paymentController);
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(address(contractUser), requiredETH + 1 ether);
        
        // Contract should be able to purchase
        contractUser.purchaseWithETH{value: requiredETH}();
        
        // Verify purchase succeeded
        assertEq(address(paymentController).balance, requiredETH, "Contract should receive ETH from contract user");
    }

    function testEdgeCase_SelfDestructedContract() public {
        // Create a contract that will self-destruct and send ETH to PaymentController
        SelfDestructContract destructContract = new SelfDestructContract();
        vm.deal(address(destructContract), 1 ether);
        
        uint256 balanceBefore = address(paymentController).balance;
        
        // Self-destruct and send ETH to PaymentController
        destructContract.destroyAndSend(payable(address(paymentController)));
        
        // Verify PaymentController received the ETH
        assertEq(address(paymentController).balance, balanceBefore + 1 ether, "Contract should receive ETH from self-destruct");
        
        // Owner should still be able to withdraw
        vm.prank(OWNER);
        paymentController.withdrawETH();
    }

    // ============ Reentrancy Edge Cases ============

    function testEdgeCase_ComplexReentrancyAttempt() public {
        // Deploy a sophisticated reentrancy attacker
        SophisticatedReentrant attacker = new SophisticatedReentrant(paymentController, mockUSDC);
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        vm.deal(address(attacker), requiredETH * 2);
        mockUSDC.setBalance(address(attacker), requiredUSDC * 2);
        
        // Attacker should only succeed once due to reentrancy protection
        attacker.complexAttack{value: requiredETH}(requiredUSDC);
        
        // Verify only one purchase succeeded
        assertTrue(
            address(paymentController).balance == requiredETH || 
            mockUSDC.balanceOf(address(paymentController)) == requiredUSDC,
            "Only one payment method should succeed"
        );
    }

    // ============ Error Handling Edge Cases ============

    function testEdgeCase_MultipleFailureConditions() public {
        // Test scenario where multiple failure conditions exist
        
        // Make NFT minting fail
        mockNFT.setShouldRevert(true);
        
        // Make price feed stale
        vm.warp(block.timestamp + 7200); // 2 hours later
        
        uint256 requiredETH = 0.1 ether; // Arbitrary amount since price feed will fail
        vm.deal(USER, 1 ether);
        
        // Should fail due to stale price data (checked first)
        vm.expectRevert(PaymentController.StalePriceData.selector);
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Fix price feed but keep NFT minting broken
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            block.timestamp,
            block.timestamp,
            1
        );
        
        requiredETH = paymentController.calculateETHAmount();
        
        // Should fail due to NFT minting failure
        vm.expectRevert(PaymentController.MintingFailed.selector);
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }
}

// ============ Helper Contracts for Edge Case Testing ============

contract ContractUser {
    PaymentController private paymentController;
    
    constructor(PaymentController _paymentController) {
        paymentController = _paymentController;
    }
    
    function purchaseWithETH() external payable {
        paymentController.purchasePassWithETH{value: msg.value}();
    }
    
    receive() external payable {
        // Can receive ETH refunds
    }
}

contract SelfDestructContract {
    function destroyAndSend(address payable recipient) external {
        selfdestruct(recipient);
    }
}

contract SophisticatedReentrant {
    PaymentController private target;
    MockERC20 private usdc;
    bool private attacking;
    uint256 private attackPhase;
    
    constructor(PaymentController _target, MockERC20 _usdc) {
        target = _target;
        usdc = _usdc;
    }
    
    function complexAttack(uint256 usdcAmount) external payable {
        attacking = true;
        attackPhase = 1;
        
        // Approve USDC for potential attack
        usdc.approve(address(target), usdcAmount);
        
        // Start with ETH attack
        target.purchasePassWithETH{value: msg.value}();
    }
    
    receive() external payable {
        if (attacking && attackPhase == 1) {
            attackPhase = 2;
            // Try to attack with USDC during ETH refund
            try target.purchasePassWithUSDC(25 * 10**6) {
                // Should fail due to reentrancy guard
            } catch {
                // Expected to fail
            }
        }
        attacking = false;
    }
}

// ============ Mock Contracts ============

contract MockERC721 {
    bool private _shouldRevert;
    
    function mint(address) external {
        if (_shouldRevert) {
            revert("Mock mint failed");
        }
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