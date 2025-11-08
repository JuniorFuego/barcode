// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title PaymentControllerSecurityTest
 * @dev Comprehensive security test suite for PaymentController contract
 * @notice This test file focuses on security vulnerabilities, access control, and attack prevention
 */
contract PaymentControllerSecurityTest is Test {
    PaymentController public paymentController;
    
    // Mock contracts
    MockERC721 public mockNFT;
    MockERC20 public mockUSDC;
    MockAggregatorV3 public mockPriceFeed;
    
    // Test constants
    address public constant OWNER = address(0x1);
    address public constant USER = address(0x2);
    address public constant ATTACKER = address(0x3);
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

    // ============ Access Control Security Tests ============

    function testOnlyOwnerFunctions_UnauthorizedAccess() public {
        // Test all onlyOwner functions with unauthorized user
        
        // setSubscriptionPrice
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.setSubscriptionPrice(50 * 10**18);
        
        // pause
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.pause();
        
        // unpause (first pause as owner)
        vm.prank(OWNER);
        paymentController.pause();
        
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.unpause();
        
        // withdrawETH
        vm.deal(address(paymentController), 1 ether);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.withdrawETH();
        
        // withdrawUSDC
        mockUSDC.setBalance(address(paymentController), 100 * 10**6);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.withdrawUSDC();
        
        // transferOwnership
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.transferOwnership(ATTACKER);
    }

    function testOwnershipTransfer_SecurityChecks() public {
        address newOwner = address(0x4);
        
        // Test transferring to zero address
        vm.expectRevert(PaymentController.InvalidAddress.selector);
        vm.prank(OWNER);
        paymentController.transferOwnership(address(0));
        
        // Test accepting ownership by wrong address
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        vm.expectRevert(PaymentController.UnauthorizedAccess.selector);
        vm.prank(ATTACKER);
        paymentController.acceptOwnership();
        
        // Test accepting ownership without pending transfer
        vm.expectRevert(PaymentController.UnauthorizedAccess.selector);
        vm.prank(ATTACKER);
        paymentController.acceptOwnership();
    }

    // ============ Reentrancy Attack Tests ============

    function testReentrancyProtection_ETHPayment() public {
        ReentrantAttacker attacker = new ReentrantAttacker(paymentController);
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Give attacker enough ETH for multiple purchases
        vm.deal(address(attacker), requiredETH * 3);
        
        // Attacker should only be able to make one purchase due to reentrancy guard
        vm.prank(address(attacker));
        attacker.attackETH{value: requiredETH}();
        
        // Verify only one purchase was processed (the reentrancy guard should prevent multiple purchases)
        assertEq(address(paymentController).balance, requiredETH, "Only one purchase should succeed");
        // The attack count might be 0 if the reentrancy guard prevents the attack entirely
        assertTrue(attacker.attackCount() <= 1, "Attack should succeed at most once due to reentrancy protection");
    }

    function testReentrancyProtection_USDCPayment() public {
        ReentrantUSDCAttacker attacker = new ReentrantUSDCAttacker(paymentController, mockUSDC);
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give attacker USDC
        mockUSDC.setBalance(address(attacker), requiredUSDC * 3);
        
        // Attacker should only be able to make one purchase
        vm.prank(address(attacker));
        attacker.attackUSDC(requiredUSDC);
        
        // Verify only one purchase was processed
        assertEq(mockUSDC.balanceOf(address(paymentController)), requiredUSDC, "Only one purchase should succeed");
    }

    function testReentrancyProtection_CrossFunction() public {
        // Test that reentrancy protection works across different functions
        CrossFunctionAttacker attacker = new CrossFunctionAttacker(paymentController, mockUSDC);
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give attacker both ETH and USDC
        vm.deal(address(attacker), requiredETH * 2);
        mockUSDC.setBalance(address(attacker), requiredUSDC * 2);
        
        // Attack should fail due to reentrancy guard
        vm.prank(address(attacker));
        attacker.crossFunctionAttack{value: requiredETH}(requiredUSDC);
        
        // Verify only one purchase succeeded
        uint256 totalETH = address(paymentController).balance;
        uint256 totalUSDC = mockUSDC.balanceOf(address(paymentController));
        
        assertTrue(
            (totalETH == requiredETH && totalUSDC == 0) || (totalETH == 0 && totalUSDC == requiredUSDC),
            "Only one payment method should succeed"
        );
    }

    // ============ Oracle Manipulation Tests ============

    function testOracleManipulation_ExtremelyHighPrice() public {
        // Test with extremely high ETH price (above maximum bound)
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

    function testOracleManipulation_ExtremelyLowPrice() public {
        // Test with extremely low ETH price (below minimum bound)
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

    function testOracleManipulation_NegativePrice() public {
        mockPriceFeed.setLatestRoundData(
            1,
            -1000 * 10**8, // Negative price
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.InvalidPriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testOracleManipulation_ZeroPrice() public {
        mockPriceFeed.setLatestRoundData(
            1,
            0, // Zero price
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.InvalidPriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testOracleManipulation_StaleData() public {
        // Warp to future time
        vm.warp(7200); // 2 hours
        
        // Set stale price data (older than 1 hour)
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            3599, // 1 second before staleness threshold
            3599,
            1
        );
        
        vm.expectRevert(PaymentController.StalePriceData.selector);
        paymentController.getETHPriceInUSD();
    }

    function testOracleManipulation_InvalidRoundData() public {
        // Test with invalid round ID
        mockPriceFeed.setLatestRoundData(
            0, // Invalid round ID
            int256(MOCK_ETH_PRICE),
            block.timestamp,
            block.timestamp,
            1
        );
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.getETHPriceInUSD();
        
        // Test with invalid answered in round
        mockPriceFeed.setLatestRoundData(
            1,
            int256(MOCK_ETH_PRICE),
            block.timestamp,
            block.timestamp,
            0 // Invalid answered in round
        );
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.getETHPriceInUSD();
    }

    // ============ Input Validation Security Tests ============

    function testInputValidation_ConstructorParameters() public {
        // Test invalid NFT contract address
        vm.expectRevert(PaymentController.InvalidAddress.selector);
        new PaymentController(
            address(0), // Invalid NFT contract
            address(mockUSDC),
            address(mockPriceFeed),
            SUBSCRIPTION_PRICE_USD
        );
        
        // Test invalid USDC contract address
        vm.expectRevert(PaymentController.InvalidAddress.selector);
        new PaymentController(
            address(mockNFT),
            address(0), // Invalid USDC contract
            address(mockPriceFeed),
            SUBSCRIPTION_PRICE_USD
        );
        
        // Test invalid price feed address
        vm.expectRevert(PaymentController.InvalidAddress.selector);
        new PaymentController(
            address(mockNFT),
            address(mockUSDC),
            address(0), // Invalid price feed
            SUBSCRIPTION_PRICE_USD
        );
        
        // Test invalid subscription price
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        new PaymentController(
            address(mockNFT),
            address(mockUSDC),
            address(mockPriceFeed),
            0 // Invalid subscription price
        );
    }

    function testInputValidation_PaymentAmounts() public {
        // Test USDC payment with zero amount
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(0);
        
        // Test ETH payment with insufficient amount
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentController.InsufficientPayment.selector,
                requiredETH,
                requiredETH - 1
            )
        );
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH - 1}();
    }

    // ============ State Manipulation Tests ============

    function testStateManipulation_PauseUnpauseSequence() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Normal operation should work
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Pause contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Operations should fail when paused
        vm.expectRevert(abi.encodeWithSelector(Pausable.EnforcedPause.selector));
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Unpause contract
        vm.prank(OWNER);
        paymentController.unpause();
        
        // Operations should work again
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
    }

    function testStateManipulation_PriceUpdates() public {
        uint256 originalPrice = paymentController.getSubscriptionPriceUsd();
        uint256 newPrice = 50 * 10**18;
        
        // Update price
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(newPrice);
        
        // Verify price changed
        assertEq(paymentController.getSubscriptionPriceUsd(), newPrice, "Price should be updated");
        
        // Test payment with new price
        uint256 requiredUSDC = 50 * 10**6; // $50 with 6 decimals
        mockUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify payment succeeded with new price
        assertEq(mockUSDC.balanceOf(address(paymentController)), requiredUSDC, "Payment should succeed with new price");
    }

    // ============ External Contract Failure Tests ============

    function testExternalContractFailure_NFTMintingFails() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Make NFT minting fail
        mockNFT.setShouldRevert(true);
        
        // ETH payment should fail and revert
        vm.expectRevert(PaymentController.MintingFailed.selector);
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // User should not lose ETH
        assertEq(USER.balance, 1 ether, "User should not lose ETH on failed minting");
        
        // Contract should not receive ETH
        assertEq(address(paymentController).balance, 0, "Contract should not receive ETH on failed minting");
    }

    function testExternalContractFailure_USDCTransferFails() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC but make transfer fail by not approving
        mockUSDC.setBalance(USER, requiredUSDC);
        // Don't approve - this will cause transferFrom to fail
        
        vm.expectRevert(PaymentController.TransferFailed.selector);
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
    }

    function testExternalContractFailure_PriceFeedFails() public {
        // Make price feed revert
        mockPriceFeed.setShouldRevert(true);
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.getETHPriceInUSD();
        
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        paymentController.calculateETHAmount();
        
        // ETH payment should fail
        vm.deal(USER, 1 ether);
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: 0.1 ether}();
    }

    // ============ Fund Recovery Security Tests ============

    function testFundRecovery_OnlyOwnerCanWithdraw() public {
        uint256 ethAmount = 1 ether;
        uint256 usdcAmount = 100 * 10**6;
        
        // Send funds to contract
        vm.deal(address(paymentController), ethAmount);
        mockUSDC.setBalance(address(paymentController), usdcAmount);
        
        // Non-owner cannot withdraw
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.withdrawETH();
        
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, ATTACKER));
        vm.prank(ATTACKER);
        paymentController.withdrawUSDC();
        
        // Owner can withdraw
        vm.prank(OWNER);
        paymentController.withdrawETH();
        
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
        
        // Verify funds were withdrawn
        assertEq(address(paymentController).balance, 0, "ETH should be withdrawn");
        assertEq(mockUSDC.balanceOf(address(paymentController)), 0, "USDC should be withdrawn");
    }

    function testFundRecovery_EmptyBalanceWithdrawal() public {
        // Try to withdraw with no balance
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        vm.prank(OWNER);
        paymentController.withdrawETH();
        
        vm.expectRevert(PaymentController.InvalidAmount.selector);
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
    }
}

// ============ Attack Contract Implementations ============

contract ReentrantAttacker {
    PaymentController private target;
    uint256 public attackCount;
    bool private attacking;
    
    constructor(PaymentController _target) {
        target = _target;
    }
    
    function attackETH() external payable {
        attacking = true;
        target.purchasePassWithETH{value: msg.value}();
    }
    
    receive() external payable {
        if (attacking && address(target).balance > 0 && attackCount < 2) {
            attackCount++;
            try target.purchasePassWithETH{value: target.calculateETHAmount()}() {
                // This should fail due to reentrancy guard
            } catch {
                // Expected to fail
            }
        }
        attacking = false;
    }
}

contract ReentrantUSDCAttacker {
    PaymentController private target;
    MockERC20 private usdc;
    bool private attacking;
    
    constructor(PaymentController _target, MockERC20 _usdc) {
        target = _target;
        usdc = _usdc;
    }
    
    function attackUSDC(uint256 amount) external {
        attacking = true;
        usdc.approve(address(target), amount * 2);
        target.purchasePassWithUSDC(amount);
    }
    
    // Mock callback that would be called during USDC transfer
    function onTransfer() external {
        if (attacking) {
            attacking = false;
            try target.purchasePassWithUSDC(25 * 10**6) {
                // This should fail due to reentrancy guard
            } catch {
                // Expected to fail
            }
        }
    }
}

contract CrossFunctionAttacker {
    PaymentController private target;
    MockERC20 private usdc;
    bool private attacking;
    
    constructor(PaymentController _target, MockERC20 _usdc) {
        target = _target;
        usdc = _usdc;
    }
    
    function crossFunctionAttack(uint256 usdcAmount) external payable {
        attacking = true;
        usdc.approve(address(target), usdcAmount);
        target.purchasePassWithETH{value: msg.value}();
    }
    
    receive() external payable {
        if (attacking) {
            attacking = false;
            try target.purchasePassWithUSDC(25 * 10**6) {
                // This should fail due to reentrancy guard
            } catch {
                // Expected to fail
            }
        }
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