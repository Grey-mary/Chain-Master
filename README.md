# Chain Master - Verifiable Randomness & Reputation System

A smart contract built for the Stacks blockchain using Clarity that provides verifiable randomness with multiple entropy sources and an integrated on-chain reputation system.

## Overview

Chain Master solves the challenge of generating secure, verifiable random numbers on-chain while maintaining network integrity through a reputation-based system. The contract combines multiple entropy sources with blockchain data to create unpredictable, yet verifiable random values.

## Features

### 🎲 Verifiable Randomness
- **Multiple Entropy Sources**: Utilizes registered entropy providers to enhance randomness quality
- **Blockchain Integration**: Combines entropy sources with Stacks block data for verifiability
- **Deterministic Verification**: All random values can be independently verified using on-chain data
- **Configurable Requirements**: Adjustable minimum entropy sources for different security levels

### 🏆 Reputation System
- **On-Chain Reputation**: Transparent reputation scores stored on the blockchain
- **Activity-Based Scoring**: Reputation increases through positive participation
- **Access Control**: Reputation gates determine access to different contract features
- **Admin Oversight**: Contract owner can boost or penalize reputation for network health

### 🛡️ Security Features
- **Owner-Only Admin Functions**: Critical parameters controlled by contract owner
- **Input Validation**: Comprehensive checks on all user inputs
- **Error Handling**: Clear error codes and messages for all failure cases
- **Source Reliability**: Entropy sources tracked for reliability and can be deactivated

## Architecture

### Data Structures

#### Entropy Sources
```clarity
{
  provider: principal,     // Address of entropy provider
  weight: uint,           // Source weight in randomness calculation
  last-used: uint,        // Last block height when source was used
  reliability-score: uint, // Score from 0-100 indicating source reliability
  is-active: bool         // Whether source is currently active
}
```

#### Randomness Requests
```clarity
{
  requester: principal,        // Address that requested randomness
  block-height: uint,         // Block height of request
  entropy-hash: (buff 32),    // Hash of combined entropy sources
  sources-used: (list 10 uint), // List of entropy source IDs used
  is-fulfilled: bool,         // Whether request has been fulfilled
  random-value: uint          // Generated random value
}
```

#### User Activity
```clarity
{
  requests-made: uint,        // Number of randomness requests made
  entropy-provided: uint,     // Amount of entropy contributed
  last-activity: uint,        // Last block of activity
  reliability-rating: uint    // User's reliability rating
}
```

## Usage

### For Entropy Providers

#### 1. Register as Entropy Source
```clarity
(contract-call? .chain-master register-entropy-source)
```
**Requirements:**
- Minimum reputation: 50
- Returns: Source ID upon successful registration
- Grants: +10 reputation points

#### 2. Maintain Active Status
- Sources are automatically tracked for reliability
- Inactive or unreliable sources may be deactivated
- Providers can deactivate their own sources

### For Randomness Consumers

#### 1. Request Random Numbers
```clarity
(contract-call? .chain-master request-randomness u3)
```
**Parameters:**
- `required-sources`: Number of entropy sources to use (uint)

**Requirements:**
- Minimum reputation: 25
- Sufficient active entropy sources must be available
- Returns: `{request-id: uint, random-value: uint}`
- Grants: +5 reputation points

#### 2. Verify Results
All randomness can be verified using:
```clarity
(contract-call? .chain-master get-randomness-request request-id)
```

### Administrative Functions

#### Reputation Management
```clarity
;; Boost user reputation (owner only)
(contract-call? .chain-master boost-reputation 'SP1234... u20)

;; Penalize user reputation (owner only)
(contract-call? .chain-master penalize-reputation 'SP1234... u10)
```

#### Source Management
```clarity
;; Update source reliability (owner only)
(contract-call? .chain-master update-source-reliability u1 u85)

;; Deactivate unreliable source
(contract-call? .chain-master deactivate-source u1)
```

#### System Configuration
```clarity
;; Set minimum entropy sources required
(contract-call? .chain-master set-min-entropy-sources u5)

;; Set base reputation for new users
(contract-call? .chain-master set-base-reputation u150)
```

## Read-Only Functions

### User Information
```clarity
;; Get user's reputation score
(contract-call? .chain-master get-reputation 'SP1234...)

;; Get user's activity statistics
(contract-call? .chain-master get-user-activity 'SP1234...)

;; Check if user can request randomness
(contract-call? .chain-master can-request-randomness 'SP1234...)
```

### System Information
```clarity
;; Get entropy source details
(contract-call? .chain-master get-entropy-source u1)

;; Get active entropy sources
(contract-call? .chain-master get-active-sources)

;; Get contract statistics
(contract-call? .chain-master get-contract-stats)
```

### Request History
```clarity
;; Get specific randomness request details
(contract-call? .chain-master get-randomness-request u123)
```

## Reputation System Details

### Initial Reputation
- New users start with base reputation (default: 100)
- Base reputation can be adjusted by contract owner

### Earning Reputation
- **Making Randomness Requests**: +5 points per request
- **Registering as Entropy Source**: +10 points
- **Admin Boost**: Variable points awarded by contract owner

### Losing Reputation
- **Admin Penalties**: Points deducted by contract owner for bad behavior
- **Minimum Floor**: Reputation cannot go below 0

### Access Levels
- **Randomness Consumer** (25+ reputation): Can request random numbers
- **Entropy Provider** (50+ reputation): Can register as entropy source
- **Full Access** (100+ reputation): All features available

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `err-owner-only` | Function restricted to contract owner |
| 101 | `err-not-found` | Requested entity does not exist |
| 102 | `err-invalid-entropy` | Invalid entropy source or parameters |
| 103 | `err-insufficient-reputation` | User's reputation too low for action |
| 104 | `err-already-exists` | Entity already exists |

## Security Considerations

### Randomness Quality
- Uses blockchain data (block height, block hash) as base entropy
- Combines multiple entropy sources to prevent single points of failure
- Simple arithmetic approach avoids complex buffer operations

### Network Protection
- Reputation system prevents spam and abuse
- Source reliability tracking maintains entropy quality
- Admin controls allow intervention when needed

### Transparency
- All operations recorded on-chain
- Reputation changes are transparent and traceable
- Random number generation is fully verifiable

## Deployment

### Prerequisites
- Stacks blockchain testnet/mainnet access
- Clarity development environment (Clarinet)
- STX tokens for contract deployment

### Steps
1. Clone the repository
2. Install Clarinet: `npm install -g @stacks/clarinet`
3. Test the contract: `clarinet check`
4. Deploy to testnet: `clarinet deploy --testnet`
5. Interact via Stacks Explorer or custom frontend

## Testing

```bash
# Check contract syntax
clarinet check

# Run unit tests
npm install
npm test

# Console testing
clarinet console
```

## Integration Examples

### Web Application Integration
```javascript
import { StacksTestnet } from '@stacks/network';
import { makeContractCall } from '@stacks/transactions';

// Request randomness
const txOptions = {
  contractAddress: 'SP1234...',
  contractName: 'chain-master',
  functionName: 'request-randomness',
  functionArgs: [uintCV(3)],
  network: new StacksTestnet(),
  // ... other options
};

const transaction = await makeContractCall(txOptions);
```

### Backend Service Integration
```javascript
// Monitor randomness requests
const response = await fetch(`${STACKS_API}/extended/v1/contract/${CONTRACT_ADDRESS}/events`);
const events = await response.json();

// Filter for randomness request events
const randomnessEvents = events.results.filter(
  event => event.contract_log?.value?.repr.includes('request-randomness')
);
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure `clarinet check` passes
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support:
- Create an issue on GitHub
- Join our Discord community
- Check the Stacks documentation at [docs.stacks.co](https://docs.stacks.co)
