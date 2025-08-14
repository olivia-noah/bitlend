# BitLend - Intelligent Credit Ecosystem for Bitcoin DeFi

[![Clarity Smart Contract](https://img.shields.io/badge/Clarity-Smart%20Contract-blue)](https://clarity-lang.org/)
[![Stacks Blockchain](https://img.shields.io/badge/Stacks-Blockchain-orange)](https://stacks.co/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

## Overview

BitLend is a revolutionary peer-to-peer lending platform that introduces a self-evolving credit system built natively on the Bitcoin blockchain via Stacks. The protocol transforms traditional lending by implementing dynamic risk assessment and algorithmic credit evolution, rewarding consistent borrowers with progressive benefits including enhanced borrowing capacity, reduced collateral requirements, and preferential interest rates.

## Features

### 🎯 Core Functionality

- **Dynamic Credit Scoring**: Self-evolving credit system (50-100 range)
- **Collateralized Lending**: Secure STX-based loan origination
- **Flexible Repayment**: Support for partial and full loan repayments
- **Risk-Based Pricing**: Interest rates dynamically calculated based on credit scores
- **Multi-Loan Support**: Users can maintain up to 20 concurrent active loans

### 📊 Credit System

- **Minimum Score**: 50 (entry level)
- **Maximum Score**: 100 (premium tier)
- **Loan Eligibility**: Minimum score of 70 required
- **Score Evolution**: +2 points per successful repayment, -10 points per default
- **Collateral Optimization**: Higher scores unlock lower collateral requirements

### 🔒 Security Features

- **Trustless Architecture**: No intermediaries required
- **Collateral Protection**: Automated collateral management
- **Default Handling**: Administrative functions for loan defaults
- **Access Control**: Owner-only administrative functions

## Smart Contract Architecture

### Data Structures

#### UserScores Map

```clarity
{
  score: uint,           // Current credit score (50-100)
  total-borrowed: uint,  // Lifetime borrowed amount in STX
  total-repaid: uint,    // Lifetime repaid amount in STX
  loans-taken: uint,     // Total loans initiated
  loans-repaid: uint,    // Successfully repaid loans count
  last-update: uint      // Last profile update block height
}
```

#### Loans Map

```clarity
{
  borrower: principal,   // Loan recipient
  amount: uint,         // Principal amount in STX
  collateral: uint,     // Locked collateral in STX
  due-height: uint,     // Repayment deadline (block height)
  interest-rate: uint,  // Applied interest rate
  is-active: bool,      // Loan status
  is-defaulted: bool,   // Default indicator
  repaid-amount: uint   // Cumulative repayments
}
```

### Key Functions

#### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `initialize-score` | Initialize user credit profile | None |
| `request-loan` | Request new loan | `amount`, `collateral`, `duration` |
| `repay-loan` | Make loan repayment | `loan-id`, `amount` |
| `mark-loan-defaulted` | Mark overdue loan as defaulted (Admin) | `loan-id` |

#### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-user-score` | Retrieve user credit profile | `UserScore` object |
| `get-loan` | Fetch loan details | `Loan` object |
| `get-user-active-loans` | Get user's active loans | List of loan IDs |

## Installation & Setup

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks development environment
- Node.js >= 16.x
- Git

### Clone Repository

```bash
git clone https://github.com/olivia-noah/bitlend.git
cd bitlend
```

### Install Dependencies

```bash
npm install
```

### Contract Validation

```bash
clarinet check
```

### Run Tests

```bash
npm test
```

## Usage Examples

### Initialize User Profile

```clarity
(contract-call? .bitlend initialize-score)
```

### Request a Loan

```clarity
(contract-call? .bitlend request-loan 
  u1000000    ;; 1 STX loan amount
  u1500000    ;; 1.5 STX collateral
  u144        ;; ~1 day duration (144 blocks)
)
```

### Repay Loan

```clarity
(contract-call? .bitlend repay-loan 
  u1          ;; loan-id
  u1050000    ;; repayment amount (principal + interest)
)
```

### Query User Score

```clarity
(contract-call? .bitlend get-user-score 'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE)
```

## Economic Model

### Interest Rate Calculation

```
Interest Rate = Base Rate (10%) - (Credit Score × 5% / 100)
```

**Examples:**

- Score 70: 6.5% interest rate
- Score 85: 5.75% interest rate  
- Score 100: 5% interest rate

### Collateral Requirements

```
Collateral Ratio = 100% - (Credit Score × 50% / 100)
```

**Examples:**

- Score 70: 65% collateral ratio
- Score 85: 57.5% collateral ratio
- Score 100: 50% collateral ratio

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1 | `ERR-UNAUTHORIZED` | Unauthorized access |
| u2 | `ERR-INSUFFICIENT-BALANCE` | Insufficient balance/collateral |
| u3 | `ERR-INVALID-AMOUNT` | Invalid loan/repayment amount |
| u4 | `ERR-LOAN-NOT-FOUND` | Loan does not exist |
| u5 | `ERR-LOAN-DEFAULTED` | Loan already defaulted |
| u6 | `ERR-INSUFFICIENT-SCORE` | Credit score below minimum |
| u7 | `ERR-ACTIVE-LOAN` | Too many active loans |
| u8 | `ERR-NOT-DUE` | Loan not yet due |
| u9 | `ERR-INVALID-DURATION` | Invalid loan duration |
| u10 | `ERR-INVALID-LOAN-ID` | Invalid loan identifier |

## Development

### Project Structure

```
bitlend/
├── contracts/
│   └── bitlend.clar          # Main contract
├── tests/
│   └── bitlend.test.ts       # Test suite
├── settings/
│   ├── Devnet.toml          # Development config
│   ├── Testnet.toml         # Testnet config
│   └── Mainnet.toml         # Production config
├── Clarinet.toml            # Clarinet configuration
├── package.json             # Node.js dependencies
├── tsconfig.json           # TypeScript configuration
└── vitest.config.js        # Test configuration
```

### Testing

The project includes comprehensive test coverage:

```bash
# Run all tests
npm test

# Check contract syntax
clarinet check

# Run specific test file
npx vitest tests/bitlend.test.ts
```

### Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Security Considerations

- **Collateral Management**: All collateral is securely held by the contract
- **Access Controls**: Administrative functions restricted to contract owner
- **Input Validation**: Comprehensive parameter validation on all public functions
- **Overflow Protection**: Safe arithmetic operations throughout
- **State Consistency**: Atomic operations ensure data integrity

## Roadmap

- [ ] Multi-collateral support (BTC, other tokens)
- [ ] Liquidation mechanisms for enhanced security
- [ ] Credit score transferability between addresses
- [ ] Integration with DeFi protocols
- [ ] Mobile wallet integration
- [ ] Advanced analytics dashboard

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
