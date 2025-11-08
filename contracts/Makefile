# PaymentController Deployment and Management Makefile

# Load environment variables
include .env
export

# Default target
.PHONY: help
help:
	@echo "PaymentController Deployment Commands:"
	@echo ""
	@echo "Setup:"
	@echo "  setup                 Install dependencies and build contracts"
	@echo "  test                  Run all tests"
	@echo ""
	@echo "Deployment:"
	@echo "  test-deployment       Test deployment configuration"
	@echo "  deploy-sepolia        Deploy to Base Sepolia testnet"
	@echo "  verify-sepolia        Verify contract on Base Sepolia"
	@echo "  validate-sepolia      Validate deployed contract"
	@echo ""
	@echo "Management:"
	@echo "  check-config          Check deployment configuration"
	@echo "  gas-estimate          Estimate deployment gas costs"
	@echo "  clean                 Clean build artifacts"
	@echo ""
	@echo "Environment variables required:"
	@echo "  PRIVATE_KEY           Private key for deployment"
	@echo "  NFT_CONTRACT_ADDRESS  Address of the NFT contract"
	@echo "  BASESCAN_API_KEY      API key for contract verification"

# Setup and build
.PHONY: setup
setup:
	@echo "Installing Foundry dependencies..."
	forge install
	@echo "Building contracts..."
	forge build
	@echo "Setup complete!"

.PHONY: test
test:
	@echo "Running contract tests..."
	forge test -vv

# Deployment commands
.PHONY: deploy-sepolia
deploy-sepolia:
	@echo "Deploying PaymentController to Base Sepolia..."
	@if [ -z "$(NFT_CONTRACT_ADDRESS)" ]; then \
		echo "Error: NFT_CONTRACT_ADDRESS not set in .env file"; \
		exit 1; \
	fi
	forge script script/DeployPaymentController.s.sol:DeployPaymentController \
		--rpc-url base_sepolia \
		--broadcast \
		--verify \
		--etherscan-api-key $(BASESCAN_API_KEY) \
		-vvvv

.PHONY: verify-sepolia
verify-sepolia:
	@echo "Verifying PaymentController on Base Sepolia..."
	@if [ -z "$(PAYMENT_CONTROLLER_ADDRESS)" ]; then \
		echo "Error: PAYMENT_CONTROLLER_ADDRESS not set in .env file"; \
		exit 1; \
	fi
	forge script script/VerifyPaymentController.s.sol:VerifyPaymentController \
		--rpc-url base_sepolia \
		-vvvv

.PHONY: validate-sepolia
validate-sepolia:
	@echo "Validating deployed PaymentController on Base Sepolia..."
	@if [ -z "$(PAYMENT_CONTROLLER_ADDRESS)" ]; then \
		echo "Error: PAYMENT_CONTROLLER_ADDRESS not set in .env file"; \
		exit 1; \
	fi
	forge script script/ValidateDeployment.s.sol:ValidateDeployment \
		--rpc-url base_sepolia \
		-vvvv

# Configuration and utilities
.PHONY: check-config
check-config:
	@echo "Checking deployment configuration..."
	@echo "Network: Base Sepolia (Chain ID: 84532)"
	@echo "USDC Token: 0x036CbD53842c5426634e7929541eC2318f3dCF7e"
	@echo "ETH/USD Price Feed: 0x4aDC67696bA383F43DD60A9e78F2C97Fbbfc7cb1"
	@echo "Subscription Price: $(SUBSCRIPTION_PRICE_USD) ($$25 USD)"
	@echo ""
	@if [ -z "$(PRIVATE_KEY)" ]; then \
		echo "❌ PRIVATE_KEY not set"; \
	else \
		echo "✅ PRIVATE_KEY set"; \
	fi
	@if [ -z "$(NFT_CONTRACT_ADDRESS)" ]; then \
		echo "❌ NFT_CONTRACT_ADDRESS not set"; \
	else \
		echo "✅ NFT_CONTRACT_ADDRESS: $(NFT_CONTRACT_ADDRESS)"; \
	fi
	@if [ -z "$(BASESCAN_API_KEY)" ]; then \
		echo "❌ BASESCAN_API_KEY not set"; \
	else \
		echo "✅ BASESCAN_API_KEY set"; \
	fi
	@if [ -n "$(PAYMENT_CONTROLLER_ADDRESS)" ]; then \
		echo "✅ PAYMENT_CONTROLLER_ADDRESS: $(PAYMENT_CONTROLLER_ADDRESS)"; \
	else \
		echo "ℹ️  PAYMENT_CONTROLLER_ADDRESS not set (will be set after deployment)"; \
	fi

.PHONY: clean
clean:
	@echo "Cleaning build artifacts..."
	forge clean
	@echo "Clean complete!"

# Gas estimation
.PHONY: gas-estimate
gas-estimate:
	@echo "Estimating deployment gas costs..."
	forge script script/DeployPaymentController.s.sol:DeployPaymentController \
		--rpc-url base_sepolia \
		--gas-estimate

# Test deployment configuration
.PHONY: test-deployment
test-deployment:
	@echo "Testing deployment configuration..."
	forge script script/TestDeployment.s.sol:TestDeployment \
		--rpc-url base_sepolia \
		-vvvv

# Local testing with forked network
.PHONY: test-fork
test-fork:
	@echo "Running tests with Base Sepolia fork..."
	forge test --fork-url base_sepolia -vv