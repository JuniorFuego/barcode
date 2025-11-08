# Payment Controller Smart Contracts

This directory contains the smart contracts for the Payment Controller system, which enables subscription payments using ETH or USDC with Chainlink price feeds integration.

## Architecture

- **PaymentController.sol**: Main contract handling payment processing and NFT minting
- **IERC721Mintable.sol**: Interface for NFT contract integration
- **DeployPaymentController.s.sol**: Deployment script for Base Sepolia

## Setup

The development environment is configured with:
- **Foundry**: Smart contract development framework
- **OpenZeppelin**: Security and utility contracts
- **Chainlink**: Price feed oracles for ETH/USD conversion
- **Base Sepolia**: Target deployment network

## Environment Variables

Copy `.env.example` to `.env` and configure:

```bash
# Required for deployment
PRIVATE_KEY=your_private_key_here
BASESCAN_API_KEY=your_basescan_api_key_here

# Contract addresses (Base Sepolia)
USDC_TOKEN_ADDRESS=0x036CbD53842c5426634e7929541eC2318f3dCF7e
ETH_USD_PRICE_FEED_ADDRESS=0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1
NFT_CONTRACT_ADDRESS=  # Set after NFT contract deployment

# Configuration
SUBSCRIPTION_PRICE_USD=25000000000000000000  # $25 with 18 decimals
```

## Usage

### Build
```shell
forge build
```

### Test
```shell
forge test
```

### Deploy to Base Sepolia
```shell
forge script script/DeployPaymentController.s.sol --rpc-url base_sepolia --private-key $PRIVATE_KEY --broadcast --verify
```

### Local Testing
```shell
# Start local node with Base Sepolia fork
anvil --fork-url https://sepolia.base.org

# Run tests with verbose output
forge test -vvv
```

## Dependencies

- **OpenZeppelin Contracts**: Security patterns (Ownable, ReentrancyGuard, Pausable)
- **Chainlink Contracts**: Price feed interfaces (AggregatorV3Interface)
- **Forge Standard Library**: Testing utilities

## Network Configuration

Configured for Base Sepolia testnet:
- Chain ID: 84532
- RPC URL: https://sepolia.base.org
- Block Explorer: https://sepolia.basescan.org

---

## Foundry Documentation

**Foundry is a blazing fast, portable and modular toolkit for Ethereum application development written in Rust.**

Foundry consists of:
- **Forge**: Ethereum testing framework (like Truffle, Hardhat and DappTools).
- **Cast**: Swiss army knife for interacting with EVM smart contracts, sending transactions and getting chain data.
- **Anvil**: Local Ethereum node, akin to Ganache, Hardhat Network.
- **Chisel**: Fast, utilitarian, and verbose solidity REPL.

For more information: https://book.getfoundry.sh/