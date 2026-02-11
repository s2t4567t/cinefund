
CineFund is a decentralized film crowdfunding platform built on the Stacks blockchain using Clarity smart contracts. It enables filmmakers to raise capital for their projects while allowing backers to receive proportional profit shares from the film's revenue. The platform manages the entire lifecycle from campaign creation, funding collection, to profit distribution.

## Core Features

### Campaign Management
- Filmmakers create crowdfunding campaigns with funding goals and deadlines
- Campaigns have configurable parameters including minimum and maximum funding amounts
- Campaign status tracking (active, funded, failed, completed)
- Automatic milestone management for production phases

### Funding System
- Backers contribute STX tokens to film projects
- Contribution tracking with proportional ownership calculation
- Refund mechanism for failed campaigns
- Campaign cancellation by creators before funding completion

### Profit Distribution
- Revenue reporting by campaign creators
- Automatic profit-sharing calculations based on contribution percentages
- Claim system for backers to withdraw their share of profits
- Transparent tracking of total revenue and distributed profits

### Governance
- Campaign owner controls for revenue reporting
- Emergency pause functionality
- Withdrawal limits and claiming windows
- Platform fee collection mechanism

## Technical Architecture

### Data Structures
- **Campaigns**: Stores project details, funding goals, deadlines, and status
- **Contributions**: Maps backers to their contribution amounts per campaign
- **Profit Claims**: Tracks distributed profits per backer
- **Revenue Records**: Maintains revenue reporting history

### Security Features
- Owner-only functions for sensitive operations
- Validation of funding amounts and deadlines
- Prevention of double-claiming profits
- Safe arithmetic operations to prevent overflows

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation

```bash
cd cinefund
npm install
```

### Running Checks

```bash
clarinet check
```

### Testing

```bash
npm test
```

## Smart Contract Functions

### Public Functions
- `create-campaign`: Launch a new film crowdfunding campaign
- `contribute`: Back a campaign with STX
- `claim-refund`: Withdraw funds from failed campaigns
- `report-revenue`: Record film revenue (owner only)
- `claim-profit`: Withdraw earned profits from successful films
- `cancel-campaign`: Cancel an unfunded campaign (owner only)
- `finalize-campaign`: Mark a campaign as completed

### Read-Only Functions
- `get-campaign-details`: Retrieve campaign information
- `get-contribution`: Check backer's contribution amount
- `get-claimable-profit`: Calculate available profits for a backer
- `get-campaign-status`: Check current campaign state
- `get-total-backers`: Count number of contributors

## Use Cases

1. **Independent Filmmakers**: Raise capital without traditional studio backing
2. **Documentary Projects**: Fund investigative journalism and storytelling
3. **Short Films**: Finance creative experimental projects
4. **Film Series**: Build community-funded episodic content
5. **International Cinema**: Enable cross-border film financing

## Project Structure

```
cinefund/
├── contracts/
│   └── cinefund.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Contributing

This is a demonstration project showcasing Clarity smart contract capabilities for crowdfunding and profit-sharing mechanisms.

## License

MIT License
