// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PaymentController} from "../src/PaymentController.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title PaymentControllerIntegrationTest
 * @dev Integration test suite for PaymentController contract with realistic mock contracts
 * @notice This test file focuses on integration testing with more realistic contract implementations
 */
contract PaymentControllerIntegrationTest is Test {
    PaymentController public paymentController;
    
    // More realistic mock contracts
    RealisticERC721 public nftContract;
    RealisticERC20 public usdcContract;
    RealisticAggregatorV3 public priceFeedContract;
    
    // Test constants
    address public constant OWNER = address(0x1);
    address public constant USER1 = address(0x2);
    address public constant USER2 = address(0x3);
    address public constant USER3 = address(0x4);
    uint256 public constant SUBSCRIPTION_PRICE_USD = 25 * 10**18;
    uint256 public constant INITIAL_ETH_PRICE = 2000 * 10**8;

    event PurchaseCompleted(
        address indexed user,
        string indexed paymentMethod,
        uint256 amount,
        uint256 indexed timestamp
    );

    function setUp() public {
        // Deploy realistic mock contracts
        nftContract = new RealisticERC721("Access Pass", "PASS");
        usdcContract = new RealisticERC20("USD Coin", "USDC", 6);
        priceFeedContract = new RealisticAggregatorV3("ETH/USD", 8);
        
        // Set up initial price feed data
        priceFeedContract.updatePrice(int256(INITIAL_ETH_PRICE));
        
        // Deploy PaymentController
        vm.prank(OWNER);
        paymentController = new PaymentController(
            address(nftContract),
            address(usdcContract),
            address(priceFeedContract),
            SUBSCRIPTION_PRICE_USD
        );
        
        // Set PaymentController as controller for NFT contract
        nftContract.setController(address(paymentController));
    }

    // ============ End-to-End Integration Tests ============

    function testIntegration_CompleteETHPurchaseFlow() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER1, 1 ether);
        
        // Verify initial state
        assertEq(nftContract.balanceOf(USER1), 0, "User should have no NFTs initially");
        assertEq(address(paymentController).balance, 0, "Contract should have no ETH initially");
        
        // Execute purchase
        vm.expectEmit(true, true, true, true);
        emit PurchaseCompleted(USER1, "ETH", requiredETH, block.timestamp);
        
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify final state
        assertEq(nftContract.balanceOf(USER1), 1, "User should have 1 NFT after purchase");
        assertEq(address(paymentController).balance, requiredETH, "Contract should have received ETH");
        assertEq(nftContract.ownerOf(1), USER1, "User should own the minted NFT");
    }

    function testIntegration_CompleteUSDCPurchaseFlow() public {
        uint256 requiredUSDC = 25 * 10**6; // $25 with 6 decimals
        
        // Give user USDC and approve spending
        usdcContract.mint(USER1, requiredUSDC);
        
        vm.prank(USER1);
        usdcContract.approve(address(paymentController), requiredUSDC);
        
        // Verify initial state
        assertEq(nftContract.balanceOf(USER1), 0, "User should have no NFTs initially");
        assertEq(usdcContract.balanceOf(address(paymentController)), 0, "Contract should have no USDC initially");
        
        // Execute purchase
        vm.expectEmit(true, true, true, true);
        emit PurchaseCompleted(USER1, "USDC", requiredUSDC, block.timestamp);
        
        vm.prank(USER1);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify final state
        assertEq(nftContract.balanceOf(USER1), 1, "User should have 1 NFT after purchase");
        assertEq(usdcContract.balanceOf(address(paymentController)), requiredUSDC, "Contract should have received USDC");
        assertEq(usdcContract.balanceOf(USER1), 0, "User should have spent all USDC");
        assertEq(nftContract.ownerOf(1), USER1, "User should own the minted NFT");
    }

    function testIntegration_MultipleUserPurchases() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        // Set up users
        vm.deal(USER1, 1 ether);
        vm.deal(USER2, 1 ether);
        usdcContract.mint(USER3, requiredUSDC);
        
        vm.prank(USER3);
        usdcContract.approve(address(paymentController), requiredUSDC);
        
        // User1 purchases with ETH
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // User2 purchases with ETH
        vm.prank(USER2);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // User3 purchases with USDC
        vm.prank(USER3);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify all users received NFTs
        assertEq(nftContract.balanceOf(USER1), 1, "User1 should have 1 NFT");
        assertEq(nftContract.balanceOf(USER2), 1, "User2 should have 1 NFT");
        assertEq(nftContract.balanceOf(USER3), 1, "User3 should have 1 NFT");
        
        // Verify NFT ownership
        assertEq(nftContract.ownerOf(1), USER1, "User1 should own NFT #1");
        assertEq(nftContract.ownerOf(2), USER2, "User2 should own NFT #2");
        assertEq(nftContract.ownerOf(3), USER3, "User3 should own NFT #3");
        
        // Verify contract balances
        assertEq(address(paymentController).balance, requiredETH * 2, "Contract should have ETH from 2 purchases");
        assertEq(usdcContract.balanceOf(address(paymentController)), requiredUSDC, "Contract should have USDC from 1 purchase");
    }

    function testIntegration_PriceUpdateAndPurchase() public {
        // Update ETH price to $3000
        uint256 newEthPrice = 3000 * 10**8;
        priceFeedContract.updatePrice(int256(newEthPrice));
        
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER1, 1 ether);
        
        // Purchase should work with new price
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify purchase succeeded
        assertEq(nftContract.balanceOf(USER1), 1, "User should have 1 NFT");
        assertEq(address(paymentController).balance, requiredETH, "Contract should have received correct ETH amount");
        
        // Verify the required ETH is less than with original price (since ETH price increased)
        uint256 originalRequiredETH = (SUBSCRIPTION_PRICE_USD * 10**18) / (INITIAL_ETH_PRICE * 10**(18 - 8));
        assertLt(requiredETH, originalRequiredETH, "Required ETH should be less with higher ETH price");
    }

    function testIntegration_SubscriptionPriceUpdateAndPurchase() public {
        uint256 newSubscriptionPrice = 50 * 10**18; // $50
        
        // Update subscription price
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(newSubscriptionPrice);
        
        // Test ETH purchase with new price
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER1, 1 ether);
        
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Test USDC purchase with new price
        uint256 requiredUSDC = 50 * 10**6; // $50 with 6 decimals
        usdcContract.mint(USER2, requiredUSDC);
        
        vm.prank(USER2);
        usdcContract.approve(address(paymentController), requiredUSDC);
        
        vm.prank(USER2);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify both purchases succeeded
        assertEq(nftContract.balanceOf(USER1), 1, "User1 should have 1 NFT");
        assertEq(nftContract.balanceOf(USER2), 1, "User2 should have 1 NFT");
    }

    // ============ Integration Failure Scenarios ============

    function testIntegration_NFTContractFailure() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER1, 1 ether);
        
        // Make NFT contract fail minting
        nftContract.setShouldFailMint(true);
        
        // Purchase should fail
        vm.expectRevert(PaymentController.MintingFailed.selector);
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify no state changes occurred
        assertEq(nftContract.balanceOf(USER1), 0, "User should have no NFTs after failed purchase");
        assertEq(address(paymentController).balance, 0, "Contract should have no ETH after failed purchase");
        assertEq(USER1.balance, 1 ether, "User should not lose ETH on failed purchase");
    }

    function testIntegration_USDCContractFailure() public {
        uint256 requiredUSDC = 25 * 10**6;
        
        // Give user USDC but make contract fail transfers
        usdcContract.mint(USER1, requiredUSDC);
        usdcContract.setShouldFailTransfer(true);
        
        vm.prank(USER1);
        usdcContract.approve(address(paymentController), requiredUSDC);
        
        // Purchase should fail
        vm.expectRevert(PaymentController.TransferFailed.selector);
        vm.prank(USER1);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Verify no state changes occurred
        assertEq(nftContract.balanceOf(USER1), 0, "User should have no NFTs after failed purchase");
        assertEq(usdcContract.balanceOf(address(paymentController)), 0, "Contract should have no USDC after failed purchase");
    }

    function testIntegration_PriceFeedFailure() public {
        vm.deal(USER1, 1 ether);
        
        // Make price feed fail
        priceFeedContract.setShouldFail(true);
        
        // Purchase should fail
        vm.expectRevert(PaymentController.PriceFeedNotWorking.selector);
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: 0.1 ether}();
        
        // Verify no state changes occurred
        assertEq(nftContract.balanceOf(USER1), 0, "User should have no NFTs after failed purchase");
        assertEq(address(paymentController).balance, 0, "Contract should have no ETH after failed purchase");
    }

    // ============ Integration Admin Functions ============

    function testIntegration_FundWithdrawal() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        // Generate some revenue
        vm.deal(USER1, 1 ether);
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        usdcContract.mint(USER2, requiredUSDC);
        vm.prank(USER2);
        usdcContract.approve(address(paymentController), requiredUSDC);
        vm.prank(USER2);
        paymentController.purchasePassWithUSDC(requiredUSDC);
        
        // Record owner balance before withdrawal
        uint256 ownerETHBefore = OWNER.balance;
        uint256 ownerUSDCBefore = usdcContract.balanceOf(OWNER);
        
        // Withdraw funds
        vm.prank(OWNER);
        paymentController.withdrawETH();
        
        vm.prank(OWNER);
        paymentController.withdrawUSDC();
        
        // Verify funds were withdrawn to owner
        assertEq(OWNER.balance, ownerETHBefore + requiredETH, "Owner should receive ETH");
        assertEq(usdcContract.balanceOf(OWNER), ownerUSDCBefore + requiredUSDC, "Owner should receive USDC");
        
        // Verify contract balances are zero
        assertEq(address(paymentController).balance, 0, "Contract should have no ETH after withdrawal");
        assertEq(usdcContract.balanceOf(address(paymentController)), 0, "Contract should have no USDC after withdrawal");
    }

    function testIntegration_EmergencyPause() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        vm.deal(USER1, 1 ether);
        
        // Normal purchase should work
        vm.prank(USER1);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Pause contract
        vm.prank(OWNER);
        paymentController.pause();
        
        // Purchases should fail when paused
        vm.deal(USER2, 1 ether);
        vm.expectRevert();
        vm.prank(USER2);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Unpause contract
        vm.prank(OWNER);
        paymentController.unpause();
        
        // Purchases should work again
        vm.prank(USER2);
        paymentController.purchasePassWithETH{value: requiredETH}();
        
        // Verify both users have NFTs
        assertEq(nftContract.balanceOf(USER1), 1, "User1 should have 1 NFT");
        assertEq(nftContract.balanceOf(USER2), 1, "User2 should have 1 NFT");
    }

    function testIntegration_OwnershipTransfer() public {
        address newOwner = address(0x5);
        uint256 newPrice = 30 * 10**18;
        
        // Transfer ownership
        vm.prank(OWNER);
        paymentController.transferOwnership(newOwner);
        
        vm.prank(newOwner);
        paymentController.acceptOwnership();
        
        // New owner should be able to use admin functions
        vm.prank(newOwner);
        paymentController.setSubscriptionPrice(newPrice);
        
        // Old owner should not be able to use admin functions
        vm.expectRevert();
        vm.prank(OWNER);
        paymentController.setSubscriptionPrice(40 * 10**18);
        
        // Verify price was updated by new owner
        assertEq(paymentController.getSubscriptionPriceUsd(), newPrice, "Price should be updated by new owner");
    }

    // ============ Integration Edge Cases ============

    function testIntegration_MaximumPurchaseVolume() public {
        uint256 requiredETH = paymentController.calculateETHAmount();
        uint256 requiredUSDC = 25 * 10**6;
        
        // Simulate high volume purchases
        address[] memory ethUsers = new address[](10);
        address[] memory usdcUsers = new address[](10);
        
        // ETH purchases
        for (uint256 i = 0; i < 10; i++) {
            ethUsers[i] = address(uint160(0x100 + i));
            vm.deal(ethUsers[i], 1 ether);
            
            vm.prank(ethUsers[i]);
            paymentController.purchasePassWithETH{value: requiredETH}();
        }
        
        // USDC purchases
        for (uint256 i = 0; i < 10; i++) {
            usdcUsers[i] = address(uint160(0x200 + i));
            usdcContract.mint(usdcUsers[i], requiredUSDC);
            
            vm.prank(usdcUsers[i]);
            usdcContract.approve(address(paymentController), requiredUSDC);
            
            vm.prank(usdcUsers[i]);
            paymentController.purchasePassWithUSDC(requiredUSDC);
        }
        
        // Verify all purchases succeeded
        for (uint256 i = 0; i < 10; i++) {
            assertEq(nftContract.balanceOf(ethUsers[i]), 1, "ETH user should have 1 NFT");
            assertEq(nftContract.balanceOf(usdcUsers[i]), 1, "USDC user should have 1 NFT");
        }
        
        // Verify contract balances
        assertEq(address(paymentController).balance, requiredETH * 10, "Contract should have ETH from 10 purchases");
        assertEq(usdcContract.balanceOf(address(paymentController)), requiredUSDC * 10, "Contract should have USDC from 10 purchases");
        
        // Verify total NFT supply
        assertEq(nftContract.totalSupply(), 20, "Total NFT supply should be 20");
    }

    function testIntegration_PriceVolatility() public {
        uint256[] memory ethPrices = new uint256[](5);
        ethPrices[0] = 1500 * 10**8; // $1500
        ethPrices[1] = 2500 * 10**8; // $2500
        ethPrices[2] = 1800 * 10**8; // $1800
        ethPrices[3] = 3200 * 10**8; // $3200
        ethPrices[4] = 2000 * 10**8; // $2000
        
        address[] memory users = new address[](5);
        
        for (uint256 i = 0; i < 5; i++) {
            users[i] = address(uint160(0x300 + i));
            vm.deal(users[i], 1 ether);
            
            // Update price
            priceFeedContract.updatePrice(int256(ethPrices[i]));
            
            // Calculate required ETH with new price
            uint256 requiredETH = paymentController.calculateETHAmount();
            
            // Purchase with updated price
            vm.prank(users[i]);
            paymentController.purchasePassWithETH{value: requiredETH}();
            
            // Verify purchase succeeded
            assertEq(nftContract.balanceOf(users[i]), 1, "User should have 1 NFT");
        }
        
        // Verify all users have NFTs despite price volatility
        for (uint256 i = 0; i < 5; i++) {
            assertEq(nftContract.balanceOf(users[i]), 1, "User should have 1 NFT");
        }
    }
}

// ============ Realistic Mock Contracts ============

contract RealisticERC721 is ERC721, Ownable {
    uint256 private _tokenIdCounter;
    address public controller;
    bool public shouldFailMint;
    
    constructor(string memory name, string memory symbol) ERC721(name, symbol) Ownable(msg.sender) {}
    
    function setController(address _controller) external onlyOwner {
        controller = _controller;
    }
    
    function setShouldFailMint(bool _shouldFail) external {
        shouldFailMint = _shouldFail;
    }
    
    function mint(address to) external {
        require(msg.sender == controller, "Only controller can mint");
        require(!shouldFailMint, "Minting is disabled");
        
        _tokenIdCounter++;
        _mint(to, _tokenIdCounter);
    }
    
    function totalSupply() external view returns (uint256) {
        return _tokenIdCounter;
    }
}

contract RealisticERC20 is IERC20 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    
    uint256 private _totalSupply;
    string public name;
    string public symbol;
    uint8 public decimals;
    bool public shouldFailTransfer;
    
    constructor(string memory _name, string memory _symbol, uint8 _decimals) {
        name = _name;
        symbol = _symbol;
        decimals = _decimals;
    }
    
    function setShouldFailTransfer(bool _shouldFail) external {
        shouldFailTransfer = _shouldFail;
    }
    
    function totalSupply() external view override returns (uint256) {
        return _totalSupply;
    }
    
    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }
    
    function transfer(address to, uint256 amount) external override returns (bool) {
        require(!shouldFailTransfer, "Transfer disabled");
        _transfer(msg.sender, to, amount);
        return true;
    }
    
    function allowance(address owner, address spender) external view override returns (uint256) {
        return _allowances[owner][spender];
    }
    
    function approve(address spender, uint256 amount) external override returns (bool) {
        _approve(msg.sender, spender, amount);
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external override returns (bool) {
        require(!shouldFailTransfer, "Transfer disabled");
        
        uint256 currentAllowance = _allowances[from][msg.sender];
        require(currentAllowance >= amount, "ERC20: insufficient allowance");
        
        _transfer(from, to, amount);
        _approve(from, msg.sender, currentAllowance - amount);
        
        return true;
    }
    
    function mint(address to, uint256 amount) external {
        _totalSupply += amount;
        _balances[to] += amount;
        emit Transfer(address(0), to, amount);
    }
    
    function _transfer(address from, address to, uint256 amount) internal {
        require(from != address(0), "ERC20: transfer from the zero address");
        require(to != address(0), "ERC20: transfer to the zero address");
        
        uint256 fromBalance = _balances[from];
        require(fromBalance >= amount, "ERC20: transfer amount exceeds balance");
        
        _balances[from] = fromBalance - amount;
        _balances[to] += amount;
        
        emit Transfer(from, to, amount);
    }
    
    function _approve(address owner, address spender, uint256 amount) internal {
        require(owner != address(0), "ERC20: approve from the zero address");
        require(spender != address(0), "ERC20: approve to the zero address");
        
        _allowances[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }
}

contract RealisticAggregatorV3 is AggregatorV3Interface {
    string public description;
    uint8 public override decimals;
    uint256 public override version;
    
    uint80 private _roundId;
    int256 private _price;
    uint256 private _updatedAt;
    bool public shouldFail;
    
    constructor(string memory _description, uint8 _decimals) {
        description = _description;
        decimals = _decimals;
        version = 1;
        _roundId = 1;
    }
    
    function setShouldFail(bool _shouldFail) external {
        shouldFail = _shouldFail;
    }
    
    function updatePrice(int256 newPrice) external {
        require(!shouldFail, "Price feed disabled");
        _roundId++;
        _price = newPrice;
        _updatedAt = block.timestamp;
    }
    
    function latestRoundData() external view override returns (
        uint80 roundId,
        int256 answer,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound
    ) {
        require(!shouldFail, "Price feed failed");
        
        return (_roundId, _price, _updatedAt, _updatedAt, _roundId);
    }
    
    function getRoundData(uint80 roundId_) external view override returns (
        uint80 roundId,
        int256 answer,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound
    ) {
        require(!shouldFail, "Price feed failed");
        
        // For simplicity, return current data for any round
        return (roundId_, _price, _updatedAt, _updatedAt, roundId_);
    }
}