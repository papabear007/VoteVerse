# VoteVerse

A sophisticated multi-level voting system for DAOs that implements weighted voting power based on time-locked governance token stakes and community reputation scores. Built on the Stacks blockchain using Clarity smart contracts.

## Overview

VoteVerse enables decentralized autonomous organizations (DAOs) to implement a more nuanced governance model where voting power is not simply proportional to token holdings, but also considers members' commitment (via time-locked stakes) and participation history (via reputation scores). This creates a governance system that rewards long-term alignment and active participation.

## Features

- **Time-Weighted Staking**: Lock governance tokens for predetermined periods to increase voting power
  - 30 days: 1.2x voting power multiplier
  - 90 days: 1.5x voting power multiplier
  - 180 days: 2.0x voting power multiplier
  - 365 days: 3.0x voting power multiplier

- **Reputation System**: Earn reputation points (0-100) through consistent voting participation
  - Reputation score provides additional voting power multiplier (1.0x to 2.0x)
  - Automatic reputation increase with each vote cast
  - Admin-adjustable for exceptional contributions

- **Proposal Management**: Create and manage governance proposals with customizable parameters
  - Configurable voting duration (default: 7 days)
  - Execution delay support for timelock mechanisms
  - Automatic proposal finalization based on vote outcomes

- **Secure Voting Mechanism**:
  - One vote per user per proposal
  - Vote weight calculated from staked amount, time commitment, and reputation
  - Immutable vote records on-chain

- **Flexible Administration**: Contract owner controls for key parameters
  - Minimum stake requirements
  - Proposal duration settings
  - Reputation score adjustments

## Technical Specifications

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity 3
- **Block Time**: ~10 minutes
- **Minimum Stake**: 1,000 tokens (configurable)
- **Default Proposal Duration**: 7 days (1,008 blocks)
- **Voting Power Calculation**: `(stake_amount × time_multiplier × reputation_multiplier) / 10,000`

### Constants

```clarity
Base Voting Power: 100 (1.0x)
Time Multipliers (in basis points):
  - 30 days:  120 (1.2x)
  - 90 days:  150 (1.5x)
  - 180 days: 200 (2.0x)
  - 365 days: 300 (3.0x)

Time Periods (in blocks):
  - 30 days:  4,320 blocks
  - 90 days:  12,960 blocks
  - 180 days: 25,920 blocks
  - 365 days: 52,560 blocks
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller lacks required permissions |
| u101 | ERR_PROPOSAL_NOT_FOUND | Proposal ID does not exist |
| u102 | ERR_PROPOSAL_EXPIRED | Proposal voting period has ended |
| u103 | ERR_PROPOSAL_NOT_ACTIVE | Proposal is not in active state |
| u104 | ERR_ALREADY_VOTED | User has already voted on this proposal |
| u105 | ERR_INSUFFICIENT_STAKE | Stake amount below minimum requirement |
| u106 | ERR_INVALID_PARAMETERS | Invalid function parameters provided |
| u107 | ERR_STAKE_NOT_FOUND | No stake record found for user |
| u108 | ERR_STAKE_LOCKED | Tokens still locked in staking period |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd VoteVerse
```

2. Navigate to the contract directory:
```bash
cd VoteVerse_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests (if available):
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Staking Tokens

Stake tokens with a lock period to gain voting power:

```clarity
;; Stake 5,000 tokens for 90 days
(contract-call? .VoteVerse stake-tokens u5000 u12960)

;; Stake 10,000 tokens for 365 days (maximum multiplier)
(contract-call? .VoteVerse stake-tokens u10000 u52560)
```

### Creating a Proposal

Create a governance proposal (requires minimum stake):

```clarity
;; Create a proposal with 2-day execution delay
(contract-call? .VoteVerse create-proposal
  "Increase Treasury Allocation"
  "Proposal to allocate 100,000 tokens to development fund for Q1 2024 initiatives"
  u288)  ;; execution-delay in blocks (2 days)
```

### Voting on a Proposal

Cast a vote on an active proposal:

```clarity
;; Vote FOR proposal #1
(contract-call? .VoteVerse vote u1 true)

;; Vote AGAINST proposal #2
(contract-call? .VoteVerse vote u2 false)
```

### Finalizing a Proposal

After the voting period ends, anyone can finalize:

```clarity
;; Finalize proposal #1
(contract-call? .VoteVerse finalize-proposal u1)
```

### Unstaking Tokens

Withdraw tokens after the lock period expires:

```clarity
;; Unstake tokens (returns staked amount)
(contract-call? .VoteVerse unstake-tokens)
```

### Querying Information

Read-only functions to retrieve data:

```clarity
;; Get your current voting power
(contract-call? .VoteVerse get-voting-power tx-sender)

;; Get proposal details
(contract-call? .VoteVerse get-proposal u1)

;; Check if proposal is active
(contract-call? .VoteVerse is-proposal-active u1)

;; Get your stake information
(contract-call? .VoteVerse get-user-stake tx-sender)

;; Get your reputation score
(contract-call? .VoteVerse get-reputation tx-sender)

;; Get current minimum stake requirement
(contract-call? .VoteVerse get-min-stake-required)
```

## Contract Functions Documentation

### Public Functions

#### `stake-tokens`
Stakes governance tokens with a specified lock period.

**Parameters:**
- `amount` (uint): Number of tokens to stake (must meet minimum requirement)
- `lock-period` (uint): Lock duration in blocks (must be 30, 90, 180, or 365 days)

**Returns:** `(ok true)` on success

**Requirements:**
- Amount must be >= minimum stake requirement
- Lock period must be one of the four valid durations

---

#### `unstake-tokens`
Withdraws staked tokens after the lock period has expired.

**Parameters:** None

**Returns:** `(ok amount)` - the amount of tokens unstaked

**Requirements:**
- User must have an active stake
- Lock period must have elapsed

---

#### `create-proposal`
Creates a new governance proposal.

**Parameters:**
- `title` (string-ascii 256): Proposal title
- `description` (string-ascii 1024): Detailed proposal description
- `execution-delay` (uint): Delay in blocks before execution after passing

**Returns:** `(ok proposal-id)` - the newly created proposal ID

**Requirements:**
- Caller must have staked >= minimum stake requirement

---

#### `vote`
Casts a vote on an active proposal.

**Parameters:**
- `proposal-id` (uint): ID of the proposal to vote on
- `vote-for` (bool): true for "yes", false for "no"

**Returns:** `(ok voting-power)` - the voting power applied to this vote

**Requirements:**
- Proposal must be active
- User must not have already voted on this proposal
- User must have voting power > 0

**Side Effects:**
- Increases user's reputation score by 1 (max 100)

---

#### `finalize-proposal`
Finalizes a proposal after the voting period ends, determining pass/fail outcome.

**Parameters:**
- `proposal-id` (uint): ID of the proposal to finalize

**Returns:** `(ok status)` - "passed" or "rejected"

**Requirements:**
- Voting period must have ended
- Proposal must still be in "active" status

---

#### `update-reputation`
Manually updates a user's reputation score (admin only).

**Parameters:**
- `user` (principal): The user's principal address
- `new-score` (uint): New reputation score (0-100)

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be contract owner
- Score must be <= 100

---

#### `set-min-stake`
Updates the minimum stake requirement (admin only).

**Parameters:**
- `new-min` (uint): New minimum stake amount

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be contract owner

---

#### `set-proposal-duration`
Updates the default proposal duration (admin only).

**Parameters:**
- `new-duration` (uint): New duration in blocks

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be contract owner
- Duration must be > 0

---

### Read-Only Functions

#### `get-user-stake`
Returns the stake information for a user.

**Parameters:**
- `user` (principal): User's principal address

**Returns:** Optional stake record with amount, stake-block, lock-period, and reputation-score

---

#### `get-proposal`
Returns the details of a specific proposal.

**Parameters:**
- `proposal-id` (uint): Proposal identifier

**Returns:** Optional proposal record with all proposal data

---

#### `get-vote`
Returns a user's vote on a specific proposal.

**Parameters:**
- `proposal-id` (uint): Proposal identifier
- `voter` (principal): Voter's principal address

**Returns:** Optional vote record with vote-for, voting-power, and block-height

---

#### `get-reputation`
Returns the reputation information for a user.

**Parameters:**
- `user` (principal): User's principal address

**Returns:** Reputation record with score and last-updated block

---

#### `get-voting-power`
Calculates the current voting power for a user based on stake and reputation.

**Parameters:**
- `user` (principal): User's principal address

**Returns:** `(ok voting-power)` - calculated voting power, or `(ok u0)` if no stake

---

#### `is-proposal-active`
Checks if a proposal is currently active and accepting votes.

**Parameters:**
- `proposal-id` (uint): Proposal identifier

**Returns:** Boolean - true if active, false otherwise

---

#### `get-proposal-nonce`
Returns the current proposal counter.

**Returns:** `(ok nonce)` - the current proposal nonce

---

#### `get-min-stake-required`
Returns the minimum stake requirement.

**Returns:** `(ok min-stake)` - the minimum stake amount

---

## Deployment Guide

### Local Deployment (Devnet)

1. Start the local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contract VoteVerse contracts/VoteVerse.clar
```

3. Interact with the contract using the Clarinet console

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --manifest-path deployments/default.testnet-plan.yaml
```

3. Verify deployment on the Stacks Explorer

### Mainnet Deployment

1. Review and audit the contract code thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deployments apply --manifest-path deployments/default.mainnet-plan.yaml
```

4. Verify the contract on the Stacks Explorer

5. Initialize contract parameters as needed using admin functions

## Security Notes

### Auditing Recommendations

- **Code Review**: This contract should undergo professional security audit before mainnet deployment
- **Testing**: Comprehensive unit and integration tests should be implemented
- **Timelock**: Consider implementing timelock mechanisms for administrative functions
- **Multi-sig**: Use multi-signature wallet for contract owner operations in production

### Security Considerations

1. **Stake Lock Validation**: Lock periods are strictly enforced; ensure users understand tokens are locked
2. **Voting Power Calculation**: Uses integer arithmetic; very large numbers may cause overflow (use appropriate token denominations)
3. **Reputation Manipulation**: Admin can set reputation scores; implement governance for this function
4. **Proposal Spam**: Minimum stake requirement prevents spam but consider rate limiting for proposals
5. **Vote Weight**: Voting power is calculated at time of vote, not at proposal creation
6. **Finalization**: Any user can finalize proposals; this is by design for decentralization

### Best Practices

- **Token Denominations**: Use appropriate token denominations to prevent arithmetic overflow
- **Proposal Review**: Implement off-chain coordination for proposal review before voting
- **Admin Keys**: Secure contract owner private keys with hardware wallet or multi-sig
- **Parameter Changes**: Announce parameter changes in advance to community
- **Emergency Procedures**: Establish clear emergency response procedures for the DAO

### Known Limitations

1. **Single Stake**: Users can only have one active stake at a time
2. **No Delegation**: Voting power cannot be delegated to other users
3. **Immutable Votes**: Votes cannot be changed once cast
4. **Simple Quorum**: No quorum requirements; majority of cast votes determines outcome
5. **Manual Finalization**: Proposals must be manually finalized after voting period

## Voting Power Calculation Example

For a user who stakes 10,000 tokens for 180 days with a reputation score of 50:

```
Stake Amount: 10,000
Time Multiplier: 200 (2.0x for 180 days)
Reputation Multiplier: 150 (1.5x for score of 50)

Voting Power = (10,000 × 200 × 150) / 10,000
             = 300,000,000 / 10,000
             = 30,000

This user has 30,000 voting power (3x their original stake)
```

## Project Structure

```
VoteVerse/
├── README.md
└── VoteVerse_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── contracts/
    │   └── VoteVerse.clar
    ├── settings/
    │   ├── Devnet.toml
    │   ├── Testnet.toml
    │   └── Mainnet.toml
    └── .vscode/
        ├── settings.json
        └── tasks.json
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

This project is provided as-is for educational and development purposes. Ensure proper legal review before production deployment.

## Support and Contact

For questions, issues, or contributions, please open an issue in the repository or contact the development team.

---

**Disclaimer**: This smart contract handles financial assets. Always perform thorough testing and security audits before deploying to production. The authors assume no liability for any losses incurred through the use of this contract.
