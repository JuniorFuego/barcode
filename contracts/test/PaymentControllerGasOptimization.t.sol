// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/**
 * @title PaymentControllerGasOptimizationTest
 * @dev Gas optimization test suite for PaymentController contract
 * @notice This test file focuses on gas efficiency and optimization verification
 */
contract PaymentControllerGasOptimizationTest is Test {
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
    
    // Gas benchmarks (these should be updated based on actual measurements)
    uint256 public constant MAX_ETH_PURCHASE_GAS = 150000;
    uint256 public constant MAX_USDC_PURCHASE_GAS = 120000;
    uint256 public constant MAX_PRICE_CALCULATION_GAS = 50000;
    uint256 public constant MAX_ADMIN_FUNCTION_GAS = 80000;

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

    // ============ Gas Efficiency Tests ============

    function testGasEfficiency_ETHPurchase() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Measure gas for ETH purchase
        uint256 gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        uint256 gasUsed = gasBefore - gasleft();
        
        // Verify gas usage is within acceptable limits
        assertLt(gasUsed, MAX_ETH_PURCHASE_GAS, "ETH purchase gas usage too high");
        
        // Log gas usage for monitoring
        emit log_named_uint("ETH Purchase Gas Used", gasUsed);
    }

    function testGasEfficiency_USDCPurchase() public {
        uint256 requiredUSDC = 25 * 10**6;
        mockUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Measure gas for USDC purchase
        uint256 gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        uint256 gasUsed = gasBefore - gasleft();
        
        // Verify gas usage is within acceptable limits
        assertLt(gasUsed, MAX_USDC_PURCHASE_GAS, "USDC purchase gas usage too high");
        
        // Log gas usage for monitoring
        emit log_named_uint("USDC Purchase Gas Used", gasUsed);
    }

    function testGasEfficiency_PriceCalculation() public {
        // Measure gas for price calculation
        uint256 gasBefore = gasleft();
        uint256 ethPrice = paymentController.getETHPriceInUSD();
        uint256 gasUsed1 = gasBefore - gasleft();
        
        gasBefore = gasleft();
        uint256 ethAmount = paymentController.calculateETHAmount();
        uint256 gasUsed2 = gasBefore - gasleft();
        
        // Verify gas usage is within acceptable limits
        assertLt(gasUsed1, MAX_PRICE_CALCULATION_GAS, "Price fetching gas usage too high");
        assertLt(gasUsed2, MAX_PRICE_CALCULATION_GAS, "ETH amount calculation gas usage too high");
        
        // Log gas usage for monitoring
        emit log_named_uint("Price Fetching Gas Used", gasUsed1);
        emit log_named_uint("ETH Amount Calculation Gas Used", gasUsed2);
        
        // Verify calculations are correct
        assertGt(ethPrice, 0, "ETH price should be positive");
        assertGt(ethAmount, 0, "ETH amount should be positive");
    }

    function testGasEfficiency_AdminFunctions() public {
        uint256 newPrice = 50 * 10**18;
        
        // Test setSubscriptionPrice gas usage
        uint256 gasBefore = gasleft();
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(newPrice);
        uint256 gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_ADMIN_FUNCTION_GAS, "setSubscriptionPrice gas usage too high");
        emit log_named_uint("setSubscriptionPrice Gas Used", gasUsed);
        
        // Test pause gas usage
        gasBefore = gasleft();
        vm.prank(OWNER);
        paymentController.pause();
        gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_ADMIN_FUNCTION_GAS, "pause gas usage too high");
        emit log_named_uint("pause Gas Used", gasUsed);
        
        // Test unpause gas usage
        gasBefore = gasleft();
        vm.prank(OWNER);
        paymentController.unpause();
        gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_ADMIN_FUNCTION_GAS, "unpause gas usage too high");
        emit log_named_uint("unpause Gas Used", gasUsed);
    }

    function testGasEfficiency_WithdrawalFunctions() public {
        uint256 ethAmount = 1 ether;
        uint256 usdcAmount = 100 * 10**6;
        
        // Set up balances
        vm.deal(address(paymentController), ethAmount);
        mockUSDC.setBalance(address(paymentController), usdcAmount);
        
        // Test ETH withdrawal gas usage
        uint256 gasBefore = gasleft();
        vm.prank(OWNER);
        paymentController.withdrawETH();
        uint256 gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_ADMIN_FUNCTION_GAS, "withdrawETH gas usage too high");
        emit log_named_uint("withdrawETH Gas Used", gasUsed);
        
        // Test USDC withdrawal gas usage
        gasBefore = gasleft();
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
        gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_ADMIN_FUNCTION_GAS, "withdrawUSDC gas usage too high");
        emit log_named_uint("withdrawUSDC Gas Used", gasUsed);
    }

    // ============ Gas Optimization Comparison Tests ============

    function testGasComparison_MultipleETHPurchases() public {
        address[] memory users = new address[](5);
        uint256[] memory gasUsages = new uint256[](5);
        uint256 requiredETH = paymentController.calculateETHAmount();
        
        // Create multiple users and measure gas for each purchase
        for (uint256 i = 0; i < 5; i++) {
            users[i] = address(uint160(0x100 + i));
            vm.deal(users[i], 1 ether);
            
            uint256 gasBefore = gasleft();
            vm.prank(users[i]);
            paymentController.purchasePassWithETH{value: requiredETH}();
            gasUsages[i] = gasBefore - gasleft();
            
            emit log_named_uint(string(abi.encodePacked("User ", vm.toString(i), " ETH Purchase Gas")), gasUsages[i]);
        }
        
        // Verify gas usage is consistent (within 50% variance due to storage operations)
        uint256 avgGas = 0;
        for (uint256 i = 0; i < 5; i++) {
            avgGas += gasUsages[i];
        }
        avgGas = avgGas / 5;
        
        for (uint256 i = 0; i < 5; i++) {
            uint256 variance = gasUsages[i] > avgGas ? gasUsages[i] - avgGas : avgGas - gasUsages[i];
            uint256 percentVariance = (variance * 100) / avgGas;
            assertLt(percentVariance, 50, "Gas usage variance too high between purchases");
        }
    }

    function testGasComparison_MultipleUSDCPurchases() public {
        address[] memory users = new address[](5);
        uint256[] memory gasUsages = new uint256[](5);
        uint256 requiredUSDC = 25 * 10**6;
        
        // Create multiple users and measure gas for each purchase
        for (uint256 i = 0; i < 5; i++) {
            users[i] = address(uint160(0x200 + i));
            mockUSDC.setBalance(users[i], requiredUSDC);
            
            vm.prank(users[i]);
            mockUSDC.approve(address(paymentController), requiredUSDC);
            
            uint256 gasBefore = gasleft();
            vm.prank(users[i]);
            paymentController.purchasePassWithUSDC(requiredUSDC);
            gasUsages[i] = gasBefore - gasleft();
            
            emit log_named_uint(string(abi.encodePacked("User ", vm.toString(i), " USDC Purchase Gas")), gasUsages[i]);
        }
        
        // Verify gas usage is consistent
        uint256 avgGas = 0;
        for (uint256 i = 0; i < 5; i++) {
            avgGas += gasUsages[i];
        }
        avgGas = avgGas / 5;
        
        for (uint256 i = 0; i < 5; i++) {
            uint256 variance = gasUsages[i] > avgGas ? gasUsages[i] - avgGas : avgGas - gasUsages[i];
            uint256 percentVariance = (variance * 100) / avgGas;
            assertLt(percentVariance, 200, "Gas usage variance too high between USDC purchases");
        }
    }

    // ============ Gas Optimization Edge Cases ============

    function testGasOptimization_ExcessETHRefund() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 excessAmount = 0.1 ether;
        uint256 totalSent = requiredETH + excessAmount;
        
        vm.deal(USER, 1 ether);
        
        // Measure gas for purchase with excess ETH (includes refund)
        uint256 gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: totalSent}();
        uint256 gasUsed = gasBefore - gasleft();
        
        // Gas usage should still be reasonable even with refund
        assertLt(gasUsed, MAX_ETH_PURCHASE_GAS + 10000, "ETH purchase with refund gas usage too high");
        
        emit log_named_uint("ETH Purchase with Refund Gas Used", gasUsed);
    }

    function testGasOptimization_PriceUpdates() public {
        uint256[] memory prices = new uint256[](3);
        prices[0] = 1500 * 10**8; // $1500
        prices[1] = 3000 * 10**8; // $3000
        prices[2] = 2500 * 10**8; // $2500
        
        uint256 requiredETH;
        vm.deal(USER, 1 ether);
        
        for (uint256 i = 0; i < prices.length; i++) {
            // Update price feed
            mockPriceFeed.setLatestRoundData(
                1,
                int256(prices[i]),
                block.timestamp,
                block.timestamp,
                1
            );
            
            // Measure gas for purchase with different prices
            requiredETH = paymentController.calculateETHAmount();
            vm.deal(USER, 1 ether);
            
            uint256 gasBefore = gasleft();
            vm.prank(USER);
            paymentController.purchasePassWithETH{value: requiredETH}();
            uint256 gasUsed = gasBefore - gasleft();
            
            assertLt(gasUsed, MAX_ETH_PURCHASE_GAS, "ETH purchase gas usage too high with different prices");
            
            emit log_named_uint(string(abi.encodePacked("ETH Purchase Gas at Price ", vm.toString(prices[i]))), gasUsed);
            
            // Reset contract balance for next iteration
            vm.deal(address(paymentController), 0);
        }
    }

    // ============ Storage Optimization Tests ============

    function testStorageOptimization_StateVariableAccess() public {
        // Test that accessing state variables is gas efficient
        uint256 gasBefore;
        uint256 gasUsed;
        
        // Test subscription price access
        gasBefore = gasleft();
        uint256 price = paymentController.getSubscriptionPriceUsd();
        gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, 10000, "State variable access gas usage too high");
        assertEq(price, SUBSCRIPTION_PRICE_USD, "Price should match initial value");
        
        emit log_named_uint("State Variable Access Gas Used", gasUsed);
    }

    function testStorageOptimization_ImmutableVariableAccess() public {
        // Test that accessing immutable variables is gas efficient
        // Note: We can't directly test immutable access, but we can test functions that use them
        
        uint256 gasBefore = gasleft();
        // This function uses immutable variables internally
        paymentController.getETHPriceInUSD();
        uint256 gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_PRICE_CALCULATION_GAS, "Immutable variable access gas usage too high");
        
        emit log_named_uint("Function Using Immutables Gas Used", gasUsed);
    }

    // ============ Event Emission Gas Tests ============

    function testEventEmission_GasEfficiency() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Measure gas including event emission
        uint256 gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        uint256 gasUsed = gasBefore - gasleft();
        
        // Event emission should not significantly increase gas usage
        assertLt(gasUsed, MAX_ETH_PURCHASE_GAS, "Event emission increases gas usage too much");
        
        emit log_named_uint("Purchase with Event Emission Gas Used", gasUsed);
    }

    // ============ External Call Optimization Tests ============

    function testExternalCallOptimization_ChainlinkIntegration() public {
        // Test that Chainlink price feed calls are optimized
        uint256 gasBefore = gasleft();
        
        // This makes external call to price feed
        uint256 price = paymentController.getETHPriceInUSD();
        uint256 gasUsed = gasBefore - gasleft();
        
        assertLt(gasUsed, MAX_PRICE_CALCULATION_GAS, "Chainlink integration gas usage too high");
        assertGt(price, 0, "Price should be positive");
        
        emit log_named_uint("Chainlink Price Feed Call Gas Used", gasUsed);
    }

    function testExternalCallOptimization_NFTMinting() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER, 1 ether);
        
        // Measure gas for purchase (includes NFT minting call)
        uint256 gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        uint256 gasUsed = gasBefore - gasleft();
        
        // NFT minting call should not make gas usage excessive
        assertLt(gasUsed, MAX_ETH_PURCHASE_GAS, "NFT minting call increases gas usage too much");
        
        emit log_named_uint("Purchase with NFT Minting Gas Used", gasUsed);
    }

    function testExternalCallOptimization_USDCTransfer() public {
        uint256 requiredUSDC = 25 * 10**6;
        mockUSDC.setBalance(USER, requiredUSDC);
        
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Measure gas for USDC purchase (includes USDC transfer call)
        uint256 gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        uint256 gasUsed = gasBefore - gasleft();
        
        // USDC transfer should not make gas usage excessive
        assertLt(gasUsed, MAX_USDC_PURCHASE_GAS, "USDC transfer increases gas usage too much");
        
        emit log_named_uint("USDC Purchase with Transfer Gas Used", gasUsed);
    }

    // ============ Gas Regression Tests ============

    function testGasRegression_BaselineMeasurement() public {
        // This test establishes baseline gas measurements for regression testing
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        vm.deal(USER, 1 ether);
        mockUSDC.setBalance(USER, requiredUSDC);
        vm.prank(USER);
        mockUSDC.approve(address(paymentController), requiredUSDC);
        
        // Measure baseline gas for all major functions
        uint256 gasBefore;
        uint256 gasUsed;
        
        // ETH purchase baseline
        gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithETH{value: requiredETH}();
        gasUsed = gasBefore - gasleft();
        emit log_named_uint("BASELINE: ETH Purchase Gas", gasUsed);
        
        // USDC purchase baseline
        gasBefore = gasleft();
        vm.prank(USER);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        gasUsed = gasBefore - gasleft();
        emit log_named_uint("BASELINE: USDC Purchase Gas", gasUsed);
        
        // Price calculation baseline
        gasBefore = gasleft();
        paymentController.getETHPriceInUSD();
        gasUsed = gasBefore - gasleft();
        emit log_named_uint("BASELINE: Price Calculation Gas", gasUsed);
        
        // Admin function baseline
        gasBefore = gasleft();
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(30 * 10**18);
        gasUsed = gasBefore - gasleft();
        emit log_named_uint("BASELINE: Admin Function Gas", gasUsed);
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