# PaymentController Deployment Checklist

Use this checklist to ensure a successful deployment of the PaymentController contract.

## Pre-Deployment Checklist

### Environment Setup
- [ ] Foundry installed and updated (`foundry up`)
- [ ] `.env` file created from `.env.example`
- [ ] Private key added to `.env` (with Base Sepolia ETH for gas)
- [ ] BaseScan API key added to `.env`
- [ ] NFT contract address added to `.env`
- [ ] Subscription price verified ($25 = 25000000000000000000)

### Configuration Verification
- [ ] Run `make check-config` - all items should show ✅
- [ ] Run `make test-deployment` - all tests should pass
- [ ] Run `make test` - all contract tests should pass

### Network Verification
- [ ] Connected to Base Sepolia testnet (Chain ID: 84532)
- [ ] Wallet has sufficient Base Sepolia ETH for deployment
- [ ] USDC token address verified: `0x036CbD53842c5426634e7929541eC2318f3dCF7e`
- [ ] ETH/USD price feed verified: `0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1`

## Deployment Process

### Step 1: Deploy Contract
- [ ] Run `make deploy-sepolia`
- [ ] Deployment successful (no errors)
- [ ] Contract address received and noted
- [ ] Contract automatically verified on BaseScan

### Step 2: Update Configuration
- [ ] Add `PAYMENT_CONTROLLER_ADDRESS` to `.env` file
- [ ] Contract address added to documentation

### Step 3: Validate Deployment
- [ ] Run `make validate-sepolia`
- [ ] All validation checks pass:
  - [ ] Contract state validation
  - [ ] Price feed validation
  - [ ] Token integration validation
  - [ ] Access control validation
  - [ ] Emergency controls validation

## Post-Deployment Verification

### Contract State
- [ ] NFT contract address set correctly
- [ ] USDC token address set correctly
- [ ] ETH/USD price feed address set correctly
- [ ] Subscription price set to $25 USD
- [ ] Owner set correctly
- [ ] Contract not paused

### Functionality Tests
- [ ] `getETHPriceInUSD()` returns valid price
- [ ] `calculateETHAmount()` returns reasonable ETH amount
- [ ] Price feed data is fresh (not stale)
- [ ] USDC token contract responds correctly

### Block Explorer Verification
- [ ] Contract verified on BaseScan
- [ ] Source code visible and correct
- [ ] Constructor parameters visible and correct
- [ ] Contract ABI available

## Integration Preparation

### NFT Contract Configuration
- [ ] NFT contract owner contacted
- [ ] PaymentController address provided to NFT contract owner
- [ ] NFT contract configured to allow PaymentController minting
- [ ] Minting permission tested (if possible)

### Application Integration
- [ ] Contract address added to Next.js application configuration
- [ ] Contract ABI exported for frontend use
- [ ] wagmi configuration updated with new contract
- [ ] tRPC procedures prepared for contract interaction

## Security Checklist

### Access Control
- [ ] Only deployer is contract owner
- [ ] Two-step ownership transfer implemented
- [ ] Emergency pause functionality available
- [ ] Withdrawal functions restricted to owner

### Contract Security
- [ ] ReentrancyGuard implemented
- [ ] Input validation in place
- [ ] Price feed validation working
- [ ] Error handling comprehensive

## Documentation

- [ ] Deployment address recorded in documentation
- [ ] Network configuration documented
- [ ] Integration instructions updated
- [ ] Team notified of successful deployment

## Troubleshooting Reference

### Common Issues
- **"NFT_CONTRACT_ADDRESS not set"**: Ensure NFT contract is deployed first
- **"Insufficient funds"**: Get Base Sepolia ETH from faucet
- **"Price feed not working"**: Check Chainlink oracle status
- **"Verification failed"**: Check BaseScan API key and try manual verification

### Emergency Procedures
- **Contract Issues**: Use `pause()` function to halt operations
- **Price Feed Issues**: Monitor Chainlink oracle status
- **Fund Recovery**: Use withdrawal functions if needed

## Final Sign-off

- [ ] Technical lead approval
- [ ] Security review completed
- [ ] Documentation updated
- [ ] Team notified
- [ ] Ready for integration testing

**Deployment Date**: ___________  
**Deployed By**: ___________  
**Contract Address**: ___________  
**Block Number**: ___________