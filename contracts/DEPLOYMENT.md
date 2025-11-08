# PaymentController Deployment Guide

This guide provides step-by-step instructions for deploying the PaymentController smart contract to Base Sepolia testnet.

## Prerequisites

### Required Software
- [Foundry](https://book.getfoundry.sh/getting-started/installation) (forge, cast, anvil)
- [Node.js](https://nodejs.org/) (for additional tooling)
- [Git](https://git-scm.com/) (for version control)

### Required Accounts and Keys
1. **Ethereum Wallet**: A wallet with Base Sepolia ETH for deployment gas fees
2. **BaseScan API Key**: For contract verification on the block explorer
3. **NFT Contract Address**: The deployed ERC-721 contract address (provided by your friend)

### Network Information
- **Network**: Base Sepolia Testnet
- **Chain ID**: 84532
- **RPC URL**: https://sepolia.base.org
- **Block Explorer**: https://sepolia.basescan.org

## Configuration

### 1. Environment Setup

Copy the example environment file and configure it:

```bash
cp .env.example .env
```

Edit `.env` file with your values:

```bash
# Private key for deployment (DO NOT commit actual private key)
PRIVATE_KEY=your_private_key_here

# Base Sepolia RPC URL (optional, using public endpoint by default)
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org

# BaseScan API key for contract verification
BASESCAN_API_KEY=your_basescan_api_key_here

# Contract addresses for Base Sepolia
USDC_TOKEN_ADDRESS=0x036CbD53842c5426634e7929541eC2318f3dCF7e
ETH_USD_PRICE_FEED_ADDRESS=0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1

# NFT contract address (to be set after your friend deploys it)
NFT_CONTRACT_ADDRESS=0x...

# Subscription price in USD (with 18 decimals) - $25
SUBSCRIPTION_PRICE_USD=25000000000000000000

# After deployment, add this:
PAYMENT_CONTROLLER_ADDRESS=0x...
```

### 2. Verify Configuration

Check that all required environment variables are set:

```bash
make check-config
```

## Deployment Process

### Step 1: Setup and Testing

1. **Install dependencies and build contracts:**
   ```bash
   make setup
   ```

2. **Run comprehensive tests:**
   ```bash
   make test
   ```

3. **Run tests with forked network (optional):**
   ```bash
   make test-fork
   ```

### Step 2: Deploy Contract

Deploy the PaymentController contract to Base Sepolia:

```bash
make deploy-sepolia
```

This command will:
- Validate all environment variables
- Deploy the contract with proper constructor parameters
- Automatically verify the contract on BaseScan
- Perform post-deployment validation checks
- Display the deployed contract address

**Important**: Save the deployed contract address and add it to your `.env` file as `PAYMENT_CONTROLLER_ADDRESS`.

### Step 3: Verify Deployment

Run comprehensive validation checks:

```bash
make validate-sepolia
```

This will verify:
- Contract state and configuration
- Price feed integration
- Token contract integration
- Access control setup
- Emergency controls

### Step 4: Manual Verification (if needed)

If automatic verification fails, you can manually verify:

```bash
make verify-sepolia
```

## Post-Deployment Configuration

### 1. Update Environment File

Add the deployed contract address to your `.env` file:

```bash
PAYMENT_CONTROLLER_ADDRESS=0x[deployed_contract_address]
```

### 2. Transfer Ownership (Recommended)

For production use, consider transferring ownership to a multisig wallet:

```bash
# Using cast (replace with actual addresses)
cast send $PAYMENT_CONTROLLER_ADDRESS \
  "transferOwnership(address)" \
  0x[multisig_wallet_address] \
  --rpc-url base_sepolia \
  --private-key $PRIVATE_KEY
```

### 3. Configure NFT Contract

Ensure the NFT contract is configured to allow the PaymentController to mint:

```bash
# This should be done by the NFT contract owner
cast send $NFT_CONTRACT_ADDRESS \
  "setController(address)" \
  $PAYMENT_CONTROLLER_ADDRESS \
  --rpc-url base_sepolia \
  --private-key $NFT_OWNER_PRIVATE_KEY
```

## Deployment Validation Checklist

After deployment, verify the following:

- [ ] Contract deployed successfully to Base Sepolia
- [ ] Contract verified on BaseScan block explorer
- [ ] All constructor parameters set correctly:
  - [ ] NFT contract address
  - [ ] USDC token address (0x036CbD53842c5426634e7929541eC2318f3dCF7e)
  - [ ] ETH/USD price feed address (0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1)
  - [ ] Subscription price ($25 USD)
- [ ] Owner set correctly
- [ ] Contract not paused
- [ ] Price feed working (returns valid ETH/USD price)
- [ ] ETH amount calculation working
- [ ] USDC token integration working

## Contract Addresses

### Base Sepolia Testnet

| Contract | Address |
|----------|---------|
| USDC Token | `0x036CbD53842c5426634e7929541eC2318f3dCF7e` |
| ETH/USD Price Feed | `0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1` |
| NFT Contract | `[To be provided]` |
| PaymentController | `[Deployed address]` |

## Troubleshooting

### Common Issues

1. **"NFT_CONTRACT_ADDRESS not set"**
   - Ensure the NFT contract is deployed first
   - Add the address to your `.env` file

2. **"Insufficient funds for gas"**
   - Ensure your wallet has enough Base Sepolia ETH
   - Get testnet ETH from [Base Sepolia faucet](https://www.coinbase.com/faucets/base-ethereum-sepolia-faucet)

3. **"Price feed not working"**
   - Check if Chainlink price feed is active on Base Sepolia
   - Verify the price feed address is correct

4. **"Contract verification failed"**
   - Check BaseScan API key is valid
   - Try manual verification with `make verify-sepolia`

### Getting Help

- Check the [Foundry documentation](https://book.getfoundry.sh/)
- Review [Base network documentation](https://docs.base.org/)
- Check [Chainlink price feeds](https://docs.chain.link/data-feeds/price-feeds/addresses)

## Security Considerations

### Before Mainnet Deployment

1. **Audit**: Consider getting a professional security audit
2. **Multisig**: Use a multisig wallet for contract ownership
3. **Gradual Rollout**: Start with small amounts and gradually increase
4. **Monitoring**: Set up monitoring for contract events and transactions
5. **Emergency Procedures**: Have procedures for pausing the contract if needed

### Operational Security

1. **Private Key Management**: Never commit private keys to version control
2. **Environment Variables**: Use secure methods to manage environment variables
3. **Access Control**: Limit who has access to deployment keys and admin functions
4. **Backup**: Keep secure backups of all deployment information

## Next Steps

After successful deployment:

1. **Integration Testing**: Test the contract with your Next.js application
2. **User Interface**: Update your frontend to use the deployed contract
3. **Event Monitoring**: Set up event monitoring for purchase tracking
4. **Documentation**: Update your application documentation with contract details
5. **Monitoring**: Set up alerts for contract events and potential issues