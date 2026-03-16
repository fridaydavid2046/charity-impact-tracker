
## Overview

This smart contract system enables donors to contribute funds to charitable campaigns while maintaining control over fund release. NGOs must submit proof-of-impact documentation, which undergoes community verification before funds become accessible. This mechanism creates a transparent, accountable donation ecosystem where every contribution is tied to measurable outcomes.

## Core Features

### Donation Management
- Donors can contribute STX tokens to specific charity campaigns
- Campaign creators (NGOs) set funding goals and deadlines
- Individual donation tracking with complete transparency
- Automatic refund mechanism if campaigns fail to meet goals

### Campaign Lifecycle
- Campaign creation with customizable parameters (goal, deadline, description)
- Active campaigns accept donations until deadline or goal reached
- Campaign status tracking (active, funded, completed, failed)
- Milestone-based fund release system

### Proof-of-Impact Verification
- NGOs submit evidence of work completed (documentation, reports, photos)
- Community-based verification through voting mechanism
- Multiple evidence submissions allowed per campaign
- Verification threshold ensures quality control

### Fund Release Controls
- Funds locked until sufficient proof provided
- Graduated release based on verification votes
- Emergency withdrawal for donors if proof insufficient
- Automatic refunds for failed campaigns

## Data Structures

### Campaigns
- Campaign ID (unique identifier)
- Creator (NGO wallet address)
- Funding goal and current balance
- Campaign deadline
- Status flags (active, goal-reached, verified)
- Evidence submission tracking

### Donations
- Donor address
- Campaign ID
- Donation amount
- Timestamp
- Refund eligibility status

### Evidence Records
- Campaign ID linkage
- Evidence description/hash
- Submission timestamp
- Verification vote count
- Approval status

## Functions

### Public Functions
- `create-campaign`: Launch new fundraising campaign
- `donate`: Contribute funds to active campaign
- `submit-evidence`: NGO submits proof of impact
- `verify-evidence`: Community votes on evidence validity
- `release-funds`: NGO claims verified funds
- `request-refund`: Donors reclaim funds from failed campaigns
- `cancel-campaign`: Creator cancels before funding goal met

### Read-Only Functions
- `get-campaign-details`: Retrieve campaign information
- `get-donation-info`: Check donation records
- `get-evidence-status`: View proof submission status
- `get-total-donations`: Calculate campaign funding totals
- `can-release-funds`: Check if funds are releasable
- `get-donor-contributions`: List donor's contribution history

## Security Features

- Reentrancy protection on fund transfers
- Access control for campaign management
- Deadline enforcement preventing late donations
- Vote manipulation prevention
- Double-refund protection

## Usage Workflow

1. **Campaign Creation**: NGO calls `create-campaign` with goal, deadline, and description
2. **Fundraising**: Donors call `donate` to contribute STX to campaigns
3. **Goal Achievement**: Campaign reaches funding target before deadline
4. **Impact Delivery**: NGO executes charitable work in real world
5. **Evidence Submission**: NGO calls `submit-evidence` with documentation
6. **Community Review**: Verifiers call `verify-evidence` to validate claims
7. **Fund Release**: Once threshold met, NGO calls `release-funds`
8. **Completion**: Campaign marked complete, funds transferred to NGO

## Configuration

- Minimum verification votes required: 3
- Evidence verification threshold: 60% approval
- Campaign minimum duration: 1000 blocks (~1 week)
- Maximum campaign duration: 52560 blocks (~1 year)

## Benefits

**For Donors:**
- Guaranteed impact verification
- Refund protection
- Complete transparency
- Direct campaign support

**For NGOs:**
- Access to global donor base
- Credibility through verification
- Automated fund management
- Reduced administrative overhead

**For Communities:**
- Participatory governance
- Fraud prevention
- Increased charity effectiveness
- Blockchain-verified impact records

## Technical Notes

Built with Clarity smart contract language for Stacks blockchain. All transactions are immutable and publicly auditable. The contract maintains complete independence without external dependencies or cross-contract calls.
