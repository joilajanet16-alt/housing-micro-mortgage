A blockchain-based platform enabling fractional ownership and micro-financing for affordable housing through on-chain mortgage origination, repayment tracking, and tokenized property rights.

## Overview

This smart contract system provides a decentralized infrastructure for creating and managing small-scale housing mortgages. Property owners can tokenize their real estate, while borrowers can secure micro-mortgages with transparent terms, automated repayment schedules, and verifiable ownership records.

## Core Features

### Property Tokenization
- Register properties with valuation and ownership details
- Mint property tokens representing fractional ownership
- Track property status and mortgage encumbrance

### Mortgage Origination
- Create customized loan terms (principal, interest rate, duration)
- Collateralize loans against tokenized property
- Automated loan approval based on predefined criteria

### Repayment Management
- Process monthly payments with interest calculations
- Track payment history and outstanding balances
- Handle early payoff scenarios
- Automatic loan closure upon full repayment

### Default Handling
- Monitor payment schedules and detect delinquencies
- Execute collateral liquidation for defaulted loans
- Transfer property ownership upon foreclosure

## Technical Specifications

**Language:** Clarity  
**Framework:** Clarinet  
**Contract Type:** Single-file implementation

## Data Structures

- **Properties Map:** Stores property details, valuations, and ownership
- **Mortgages Map:** Contains loan terms, balances, and payment schedules
- **Payments Map:** Records all payment transactions
- **Balances Map:** Tracks user token holdings

## Key Functions

- `register-property`: Add new properties to the platform
- `create-mortgage`: Originate a new micro-mortgage
- `make-payment`: Process mortgage repayments
- `check-default`: Verify payment status
- `liquidate-collateral`: Handle defaulted loans
- `get-mortgage-details`: Retrieve loan information
- `get-property-info`: Access property data

## Installation

```bash
git clone <repository-url>
cd housing-micro-mortgage
clarinet check
```

## Usage

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Console interaction
clarinet console
```

## Development

The contract enforces strict validation rules:
- Property valuations must be positive
- Interest rates capped at reasonable limits
- Payment amounts must match or exceed minimum due
- Only authorized parties can execute sensitive operations

## Security Considerations

- Ownership verification for all property operations
- Payment tracking prevents double-spending
- Default detection uses block height for time-based logic
- Collateral protection during active mortgage periods

## License

MIT License
