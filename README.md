# DonationDAO

Charitable donation voting protocol enabling community-driven cause allocation with transparent fund routing and impact tracking oracles.

## Overview

DonationDAO is a decentralized autonomous organization built on the Stacks blockchain using Clarity smart contracts. It empowers communities to collectively manage charitable donations through a transparent governance system where donors propose causes, vote on fund allocation, and track the real-world impact of their contributions through oracle-verified reporting.

## Features

### Donation Management
- **STX Donations**: Accept native STX token donations to the community pool
- **Donor Registry**: Track individual donor contributions, voting power, and donation history
- **Transparent Fund Tracking**: Real-time visibility into total donations and available funds

### Cause Proposal System
- **Community Proposals**: Any donor can propose charitable causes for funding consideration
- **Cause Details**: Each proposal includes name, description, recipient address, and requested amount
- **Status Lifecycle**: Causes progress through defined states (Proposed, Voting, Approved, Rejected, Funded, Completed)

### Voting Mechanism
- **Weighted Voting**: Voting power proportional to donation amounts
- **Time-Bound Voting Periods**: Configurable voting windows (~10 days default)
- **Quorum Requirements**: Minimum vote thresholds ensure community consensus
- **One-Vote-Per-Donor**: Each donor can vote once per cause

### Fund Allocation
- **Owner-Controlled Disbursement**: Contract owner allocates approved funds to causes
- **Partial Disbursements**: Support for staged fund releases
- **Direct Recipient Transfers**: Funds transferred directly to cause recipients

### Impact Tracking
- **Oracle Integration**: Dedicated oracle address for verified impact reporting
- **Impact Metrics**: Track impact scores and beneficiaries reached
- **Report Verification**: Cryptographic hash verification for report integrity

## Technical Specifications

| Property | Value |
|----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Voting Period | 1440 blocks (~10 days) |
| Minimum Votes Required | 3 |
| Quorum Percentage | 10% |

### Cause Status Codes

| Status | Code | Description |
|--------|------|-------------|
| PROPOSED | 0 | Cause submitted, awaiting voting |
| VOTING | 1 | Active voting period |
| APPROVED | 2 | Voting passed, awaiting funding |
| REJECTED | 3 | Voting failed |
| FUNDED | 4 | Funds allocated |
| COMPLETED | 5 | Impact verified, cause complete |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | u100 | Caller lacks permission |
| ERR-CAUSE-NOT-FOUND | u101 | Invalid cause ID |
| ERR-CAUSE-ALREADY-EXISTS | u102 | Duplicate cause |
| ERR-INSUFFICIENT-FUNDS | u103 | Not enough funds available |
| ERR-VOTING-CLOSED | u104 | Voting period ended |
| ERR-VOTING-ACTIVE | u105 | Voting still in progress |
| ERR-ALREADY-VOTED | u106 | Donor already voted |
| ERR-INVALID-AMOUNT | u107 | Zero or invalid amount |
| ERR-CAUSE-NOT-ACTIVE | u108 | Cause not in active state |
| ERR-CAUSE-NOT-APPROVED | u109 | Cause not approved |
| ERR-INVALID-ORACLE | u110 | Caller is not the oracle |
| ERR-DISBURSEMENT-FAILED | u111 | Fund transfer failed |
| ERR-NO-VOTING-POWER | u112 | No voting power available |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/DonationDAO.git
cd DonationDAO
```

2. Install dependencies:
```bash
cd DonationDAO_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Making a Donation

```clarity
;; Donate 1000 STX (in microSTX)
(contract-call? .DonationDAO donate u1000000000)
```

### Proposing a Cause

```clarity
;; Propose a new charitable cause
(contract-call? .DonationDAO propose-cause
    "Clean Water Initiative"
    "Provide clean water access to rural communities in developing regions"
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u500000000)
```

### Voting on a Cause

```clarity
;; Vote in favor of cause ID 1
(contract-call? .DonationDAO vote u1 true)

;; Vote against cause ID 1
(contract-call? .DonationDAO vote u1 false)
```

### Querying Contract State

```clarity
;; Get donor information
(contract-call? .DonationDAO get-donor-info 'SP1234...)

;; Get cause details
(contract-call? .DonationDAO get-cause u1)

;; Check available funds
(contract-call? .DonationDAO get-available-funds)

;; Check if voting is active
(contract-call? .DonationDAO is-voting-active u1)
```

## Contract Functions Documentation

### Public Functions

#### donate
```clarity
(define-public (donate (amount uint)))
```
Donate STX tokens to the DAO pool. Updates donor records and voting power.
- **Parameters**: `amount` - Amount in microSTX
- **Returns**: `(ok uint)` - Donated amount
- **Requirements**: Amount must be greater than zero

#### propose-cause
```clarity
(define-public (propose-cause (name (string-ascii 64)) (description (string-ascii 256)) (recipient principal) (requested-amount uint)))
```
Submit a new charitable cause for community consideration.
- **Parameters**:
  - `name` - Cause name (max 64 characters)
  - `description` - Cause description (max 256 characters)
  - `recipient` - Address to receive funds
  - `requested-amount` - Amount requested in microSTX
- **Returns**: `(ok uint)` - New cause ID
- **Requirements**: Caller must be a registered donor

#### start-voting
```clarity
(define-public (start-voting (cause-id uint)))
```
Initiate voting period for a proposed cause.
- **Parameters**: `cause-id` - ID of the cause
- **Returns**: `(ok bool)`
- **Requirements**: Contract owner only; cause must be in PROPOSED status

#### vote
```clarity
(define-public (vote (cause-id uint) (vote-for bool)))
```
Cast a vote on an active cause.
- **Parameters**:
  - `cause-id` - ID of the cause
  - `vote-for` - `true` to approve, `false` to reject
- **Returns**: `(ok bool)`
- **Requirements**: Voting must be active; caller must have voting power; caller must not have already voted

#### finalize-voting
```clarity
(define-public (finalize-voting (cause-id uint)))
```
Close voting period and determine outcome.
- **Parameters**: `cause-id` - ID of the cause
- **Returns**: `(ok bool)`
- **Requirements**: Voting period must have ended

#### allocate-funds
```clarity
(define-public (allocate-funds (cause-id uint) (amount uint)))
```
Allocate funds to an approved cause.
- **Parameters**:
  - `cause-id` - ID of the approved cause
  - `amount` - Amount to allocate in microSTX
- **Returns**: `(ok bool)`
- **Requirements**: Contract owner only; cause must be APPROVED; sufficient funds available

#### disburse-funds
```clarity
(define-public (disburse-funds (cause-id uint) (amount uint)))
```
Transfer allocated funds to cause recipient.
- **Parameters**:
  - `cause-id` - ID of the funded cause
  - `amount` - Amount to disburse in microSTX
- **Returns**: `(ok bool)`
- **Requirements**: Contract owner only; cause must be FUNDED; amount within allocation

#### submit-impact-report
```clarity
(define-public (submit-impact-report (cause-id uint) (impact-score uint) (beneficiaries-reached uint) (report-hash (buff 32))))
```
Submit verified impact metrics for a cause.
- **Parameters**:
  - `cause-id` - ID of the cause
  - `impact-score` - Numerical impact score
  - `beneficiaries-reached` - Number of beneficiaries
  - `report-hash` - 32-byte hash of full report
- **Returns**: `(ok bool)`
- **Requirements**: Oracle address only

#### set-impact-oracle
```clarity
(define-public (set-impact-oracle (new-oracle principal)))
```
Update the oracle address for impact reporting.
- **Parameters**: `new-oracle` - New oracle principal
- **Returns**: `(ok bool)`
- **Requirements**: Contract owner only

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-donor-info` | `(donor principal)` | `(optional {...})` | Retrieve donor details |
| `get-cause` | `(cause-id uint)` | `(optional {...})` | Get cause information |
| `get-vote` | `(cause-id uint, voter principal)` | `(optional {...})` | Get vote record |
| `get-impact-report` | `(cause-id uint)` | `(optional {...})` | Get impact report |
| `get-total-donations` | None | `uint` | Total donations received |
| `get-available-funds` | None | `uint` | Funds available for allocation |
| `get-total-donors` | None | `uint` | Number of unique donors |
| `get-cause-count` | None | `uint` | Total causes proposed |
| `get-impact-oracle` | None | `principal` | Current oracle address |
| `is-voting-active` | `(cause-id uint)` | `bool` | Check if voting is open |
| `get-voting-power` | `(donor principal)` | `uint` | Get donor voting power |
| `has-voted` | `(cause-id uint, voter principal)` | `bool` | Check if donor voted |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd DonationDAO_contract
clarinet console
```

2. Run contract checks:
```bash
clarinet check
```

3. Execute tests:
```bash
npm test
```

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployment generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production configuration

2. Generate mainnet deployment:
```bash
clarinet deployment generate --mainnet
```

3. Review deployment plan carefully before proceeding

4. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

## Project Structure

```
DonationDAO/
├── README.md
├── DonationDAO_contract/
│   ├── Clarinet.toml           # Clarinet configuration
│   ├── contracts/
│   │   └── DonationDAO.clar    # Main contract
│   ├── tests/                   # Test files
│   ├── settings/                # Deployment configurations
│   ├── package.json            # Node dependencies
│   ├── tsconfig.json           # TypeScript configuration
│   └── vitest.config.js        # Test runner configuration
└── .gitignore
```

## Security Notes

### Access Control
- **Contract Owner**: The deploying address becomes the permanent contract owner with exclusive rights to:
  - Start voting periods
  - Allocate funds to approved causes
  - Disburse funds to recipients
  - Update the impact oracle address
- **Donors**: Any address that has donated can propose causes and vote
- **Oracle**: Only the designated oracle can submit impact reports

### Fund Safety
- All donations are held in the contract until explicitly disbursed
- Funds can only be sent to recipient addresses specified in approved causes
- Disbursements cannot exceed allocated amounts
- Available funds tracking prevents over-allocation

### Voting Integrity
- One vote per donor per cause prevents double voting
- Voting power is based on actual donations, not account count
- Votes cannot be changed after casting
- Voting periods are enforced by block height

### Best Practices for Operators
1. **Oracle Selection**: Choose a trusted, reliable oracle service for impact verification
2. **Voting Period**: Ensure adequate time for community participation before finalizing votes
3. **Fund Verification**: Verify recipient addresses before initiating disbursements
4. **Staged Disbursements**: Consider partial disbursements tied to milestone completion
5. **Monitoring**: Regularly monitor contract state and fund balances

### Known Limitations
- Contract owner is immutable after deployment
- Voting power is cumulative and never decreases
- No mechanism to revoke or modify existing proposals
- Oracle address change affects all pending impact reports

## License

This project is open source. See LICENSE file for details.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the project repository.
