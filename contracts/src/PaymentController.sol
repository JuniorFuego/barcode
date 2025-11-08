// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// OpenZeppelin imports for security and access control
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

// Chainlink price feed interface
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

// Local interfaces
import {IERC721Mintable} from "./interfaces/IERC721Mintable.sol";

/**
 * @title PaymentController
 * @dev Smart contract for handling subscription payments with dual payment support (ETH/USDC)
 * @notice This contract integrates with Chainlink price feeds and ERC721 NFT contracts
 */
contract PaymentController is Ownable, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;

    // Custom errors for gas-efficient error handling
    error InsufficientPayment(uint256 required, uint256 provided);
    error ContractCurrentlyPaused();
    error InvalidPriceData();
    error StalePriceData();
    error TransferFailed();
    error MintingFailed();
    error InvalidAddress();
    error InvalidAmount();
    error PriceDataTooOld();
    error PriceFeedNotWorking();
    error UnauthorizedAccess();

    // ============ Immutable State Variables ============
    /// @notice Address of the ERC721 NFT contract for minting access passes
    address public immutable NFT_CONTRACT;
    
    /// @notice Address of the USDC token contract
    address public immutable USDC_TOKEN;
    
    /// @notice Address of the Chainlink ETH/USD price feed
    address public immutable ETH_USD_PRICE_FEED;

    // ============ Mutable State Variables ============
    /// @notice Subscription price in USD (18 decimals)
    uint256 public subscriptionPriceUsd;
    
    /// @notice Address of the pending owner for two-step ownership transfer
    address public pendingOwner;
    
    /// @notice Mapping to track when each user last purchased/renewed their subscription
    mapping(address => uint256) public lastPurchaseTimestamp;

    // ============ Constants ============
    /// @notice Decimals used for USD price calculations
    uint256 public constant PRICE_DECIMALS = 18;
    
    /// @notice Decimals used by Chainlink price feeds
    uint256 public constant CHAINLINK_DECIMALS = 8;
    
    /// @notice Maximum age for price data (1 hour)
    uint256 public constant PRICE_STALENESS_THRESHOLD = 3600;

    // ============ Events ============
    /// @notice Emitted when a user successfully purchases a subscription pass
    /// @param user The address of the user who made the purchase
    /// @param paymentMethod The payment method used ("ETH" or "USDC")
    /// @param amount The amount paid (in wei for ETH, in USDC units for USDC)
    /// @param timestamp The timestamp when the purchase was completed
    event PurchaseCompleted(
        address indexed user,
        string indexed paymentMethod,
        uint256 amount,
        uint256 indexed timestamp
    );
    
    /// @notice Emitted when the subscription price is updated
    /// @param oldPrice The previous subscription price in USD (18 decimals)
    /// @param newPrice The new subscription price in USD (18 decimals)
    /// @param updatedBy The address that updated the price
    /// @param timestamp The timestamp when the price was updated
    event SubscriptionPriceUpdated(
        uint256 oldPrice,
        uint256 newPrice,
        address indexed updatedBy,
        uint256 indexed timestamp
    );
    
    /// @notice Emitted when the contract is paused
    /// @param pausedBy The address that paused the contract
    /// @param timestamp The timestamp when the contract was paused
    event ContractPaused(address indexed pausedBy, uint256 indexed timestamp);
    
    /// @notice Emitted when the contract is unpaused
    /// @param unpausedBy The address that unpaused the contract
    /// @param timestamp The timestamp when the contract was unpaused
    event ContractUnpaused(address indexed unpausedBy, uint256 indexed timestamp);
    
    /// @notice Emitted when funds are withdrawn from the contract
    /// @param tokenType The type of token withdrawn ("ETH" or "USDC")
    /// @param amount The amount withdrawn
    /// @param withdrawnBy The address that initiated the withdrawal
    /// @param recipient The address that received the funds
    /// @param timestamp The timestamp when the withdrawal occurred
    event FundsWithdrawn(
        string indexed tokenType,
        uint256 amount,
        address indexed withdrawnBy,
        address indexed recipient,
        uint256 timestamp
    );
    
    /// @notice Emitted when ownership transfer is initiated
    /// @param previousOwner The current owner who initiated the transfer
    /// @param newOwner The address of the pending new owner
    /// @param timestamp The timestamp when the transfer was initiated
    event OwnershipTransferStarted(
        address indexed previousOwner, 
        address indexed newOwner,
        uint256 indexed timestamp
    );
    
    /// @notice Emitted when ownership transfer is completed
    /// @param previousOwner The previous owner
    /// @param newOwner The new owner
    /// @param timestamp The timestamp when the ownership was transferred
    event OwnershipTransferred(
        address indexed previousOwner,
        address indexed newOwner,
        uint256 indexed timestamp
    );

    /**
     * @dev Constructor to initialize the PaymentController contract
     * @param _nftContract Address of the ERC721 NFT contract
     * @param _usdcToken Address of the USDC token contract
     * @param _ethUsdPriceFeed Address of the Chainlink ETH/USD price feed
     * @param _subscriptionPriceUsd Initial subscription price in USD (18 decimals)
     */
    constructor(
        address _nftContract,
        address _usdcToken,
        address _ethUsdPriceFeed,
        uint256 _subscriptionPriceUsd
    ) Ownable(msg.sender) {
        // Validate constructor parameters
        if (_nftContract == address(0)) revert InvalidAddress();
        if (_usdcToken == address(0)) revert InvalidAddress();
        if (_ethUsdPriceFeed == address(0)) revert InvalidAddress();
        if (_subscriptionPriceUsd == 0) revert InvalidAmount();

        // Set immutable state variables
        NFT_CONTRACT = _nftContract;
        USDC_TOKEN = _usdcToken;
        ETH_USD_PRICE_FEED = _ethUsdPriceFeed;
        
        // Set initial subscription price
        subscriptionPriceUsd = _subscriptionPriceUsd;
    }

    // ============ Chainlink Price Feed Functions ============

    /**
     * @notice Get the current ETH price in USD from Chainlink oracle
     * @dev Fetches price data from Chainlink ETH/USD price feed with validation
     * @return price The current ETH price in USD (18 decimals)
     */
    function getETHPriceInUSD() public view returns (uint256 price) {
        AggregatorV3Interface priceFeed = AggregatorV3Interface(ETH_USD_PRICE_FEED);
        
        try priceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 answer,
            uint256 /* startedAt */,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            // Validate that we got a valid response
            if (roundId == 0 || answeredInRound == 0) revert PriceFeedNotWorking();
            
            // Check if price data is stale (older than PRICE_STALENESS_THRESHOLD)
            if (block.timestamp - updatedAt > PRICE_STALENESS_THRESHOLD) {
                revert StalePriceData();
            }
            
            // Validate price is positive
            if (answer <= 0) revert InvalidPriceData();
            
            // Validate price is within reasonable bounds (between $100 and $100,000)
            // This prevents oracle manipulation attacks
            uint256 minPrice = 100 * 10**CHAINLINK_DECIMALS; // $100
            uint256 maxPrice = 100000 * 10**CHAINLINK_DECIMALS; // $100,000
            if (uint256(answer) < minPrice || uint256(answer) > maxPrice) {
                revert InvalidPriceData();
            }
            
            // Convert from Chainlink decimals (8) to our price decimals (18)
            price = uint256(answer) * 10**(PRICE_DECIMALS - CHAINLINK_DECIMALS);
            
        } catch {
            // If any error occurs during the price feed call, revert
            revert PriceFeedNotWorking();
        }
    }

    /**
     * @notice Calculate the required ETH amount for the subscription price
     * @dev Uses current ETH/USD price to calculate ETH equivalent of subscription price
     * @return ethAmount The required ETH amount (18 decimals)
     */
    function calculateETHAmount() public view returns (uint256 ethAmount) {
        uint256 ethPriceUsd = getETHPriceInUSD();
        
        // Calculate required ETH: subscriptionPriceUsd / ethPriceUsd
        // Both values have 18 decimals, so we need to divide by 10^18 to get the correct result
        ethAmount = (subscriptionPriceUsd * 10**PRICE_DECIMALS) / ethPriceUsd;
    }

    // ============ Payment Processing Functions ============

    /**
     * @notice Purchase a subscription pass using ETH
     * @dev Validates ETH amount against current price, mints NFT, and refunds excess ETH
     */
    function purchasePassWithETH() external payable nonReentrant whenNotPaused {
        // Calculate required ETH amount using current price
        uint256 requiredETH = calculateETHAmount();
        
        // Validate that sufficient ETH was sent
        if (msg.value < requiredETH) {
            revert InsufficientPayment(requiredETH, msg.value);
        }
        
        // Mint NFT to the user
        try IERC721Mintable(NFT_CONTRACT).mint(msg.sender) {
            // NFT minting successful, continue with payment processing
        } catch {
            revert MintingFailed();
        }
        
        // Calculate excess ETH to refund
        uint256 excessETH = msg.value - requiredETH;
        
        // Refund excess ETH if any
        if (excessETH > 0) {
            (bool success, ) = payable(msg.sender).call{value: excessETH}("");
            if (!success) {
                revert TransferFailed();
            }
        }
        
        // Record purchase timestamp for subscription tracking
        lastPurchaseTimestamp[msg.sender] = block.timestamp;
        
        // Emit purchase completed event
        emit PurchaseCompleted(
            msg.sender,
            "ETH",
            requiredETH,
            block.timestamp
        );
    }

    /**
     * @notice Purchase a subscription pass using USDC
     * @dev Validates USDC amount against subscription price, transfers USDC, and mints NFT
     * @param amount The amount of USDC to pay (must be >= subscription price)
     */
    function purchasePassWithUSDC(uint256 amount) external nonReentrant whenNotPaused {
        // Validate amount is not zero
        if (amount == 0) {
            revert InvalidAmount();
        }
        
        // Validate that sufficient USDC amount is provided
        // USDC has 6 decimals, so we need to convert subscription price from 18 to 6 decimals
        uint256 requiredUSDC = subscriptionPriceUsd / 10**(PRICE_DECIMALS - 6);
        
        if (amount < requiredUSDC) {
            revert InsufficientPayment(requiredUSDC, amount);
        }
        
        // Transfer USDC from user to contract using SafeERC20
        IERC20 usdcToken = IERC20(USDC_TOKEN);
        
        try usdcToken.transferFrom(msg.sender, address(this), amount) {
            // USDC transfer successful, continue with NFT minting
        } catch {
            revert TransferFailed();
        }
        
        // Mint NFT to the user
        try IERC721Mintable(NFT_CONTRACT).mint(msg.sender) {
            // NFT minting successful, payment processing complete
        } catch {
            // If NFT minting fails, we need to refund the USDC
            // Transfer USDC back to user
            try usdcToken.transfer(msg.sender, amount) {
                // Refund successful, now revert with minting error
                revert MintingFailed();
            } catch {
                // Both minting and refund failed - this is a critical error
                revert MintingFailed();
            }
        }
        
        // Record purchase timestamp for subscription tracking
        lastPurchaseTimestamp[msg.sender] = block.timestamp;
        
        // Emit purchase completed event
        emit PurchaseCompleted(
            msg.sender,
            "USDC",
            amount,
            block.timestamp
        );
    }

    // ============ Administrative Functions ============

    /**
     * @notice Pause the contract to stop all purchases
     * @dev Only owner can pause the contract
     */
    function pause() external onlyOwner {
        _pause();
        emit ContractPaused(msg.sender, block.timestamp);
    }

    /**
     * @notice Unpause the contract to resume purchases
     * @dev Only owner can unpause the contract
     */
    function unpause() external onlyOwner {
        _unpause();
        emit ContractUnpaused(msg.sender, block.timestamp);
    }

    /**
     * @notice Set the subscription price in USD
     * @dev Only owner can update the subscription price
     * @param newPriceUsd New subscription price in USD (18 decimals)
     */
    function setSubscriptionPrice(uint256 newPriceUsd) external onlyOwner {
        if (newPriceUsd == 0) {
            revert InvalidAmount();
        }
        
        uint256 oldPrice = subscriptionPriceUsd;
        subscriptionPriceUsd = newPriceUsd;
        
        emit SubscriptionPriceUpdated(oldPrice, newPriceUsd, msg.sender, block.timestamp);
    }

    /**
     * @notice Withdraw collected ETH from the contract
     * @dev Only owner can withdraw ETH
     */
    function withdrawETH() external onlyOwner {
        uint256 balance = address(this).balance;
        if (balance == 0) {
            revert InvalidAmount();
        }
        
        (bool success, ) = payable(owner()).call{value: balance}("");
        if (!success) {
            revert TransferFailed();
        }
        
        emit FundsWithdrawn("ETH", balance, msg.sender, owner(), block.timestamp);
    }

    /**
     * @notice Withdraw collected USDC from the contract
     * @dev Only owner can withdraw USDC
     */
    function withdrawUSDC() external onlyOwner {
        IERC20 usdcToken = IERC20(USDC_TOKEN);
        uint256 balance = usdcToken.balanceOf(address(this));
        
        if (balance == 0) {
            revert InvalidAmount();
        }
        
        usdcToken.safeTransfer(owner(), balance);
        
        emit FundsWithdrawn("USDC", balance, msg.sender, owner(), block.timestamp);
    }

    /**
     * @notice Start ownership transfer to a new owner
     * @dev Only current owner can initiate transfer
     * @param newOwner Address of the new owner
     */
    function transferOwnership(address newOwner) public override onlyOwner {
        if (newOwner == address(0)) {
            revert InvalidAddress();
        }
        
        pendingOwner = newOwner;
        emit OwnershipTransferStarted(owner(), newOwner, block.timestamp);
    }

    /**
     * @notice Accept ownership transfer
     * @dev Only pending owner can accept the transfer
     */
    function acceptOwnership() external {
        if (msg.sender != pendingOwner) {
            revert UnauthorizedAccess();
        }
        
        address oldOwner = owner();
        _transferOwnership(pendingOwner);
        pendingOwner = address(0);
        
        emit OwnershipTransferred(oldOwner, owner(), block.timestamp);
    }

    // ============ View Functions ============

    /**
     * @notice Get the current subscription price in USD
     * @return The subscription price in USD (18 decimals)
     */
    function getSubscriptionPriceUsd() external view returns (uint256) {
        return subscriptionPriceUsd;
    }
    
    /**
     * @notice Check if a user has an active subscription (within 30 days of last purchase)
     * @dev Returns true if user purchased within the last 30 days
     * @param user The address to check subscription status for
     * @return True if subscription is active, false otherwise
     */
    function isSubscriptionActive(address user) external view returns (bool) {
        uint256 lastPurchase = lastPurchaseTimestamp[user];
        if (lastPurchase == 0) {
            return false; // Never purchased
        }
        return (block.timestamp - lastPurchase) <= 30 days;
    }
    
    /**
     * @notice Get the timestamp when a user last purchased/renewed their subscription
     * @param user The address to check
     * @return The timestamp of the last purchase (0 if never purchased)
     */
    function getLastPurchaseTimestamp(address user) external view returns (uint256) {
        return lastPurchaseTimestamp[user];
    }
    
    /**
     * @notice Get the expiration timestamp for a user's subscription
     * @param user The address to check
     * @return The timestamp when the subscription expires (0 if never purchased)
     */
    function getSubscriptionExpiry(address user) external view returns (uint256) {
        uint256 lastPurchase = lastPurchaseTimestamp[user];
        if (lastPurchase == 0) {
            return 0;
        }
        return lastPurchase + 30 days;
    }
}