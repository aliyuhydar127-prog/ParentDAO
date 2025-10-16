
## Overview

ParentDAO is a decentralized autonomous organization (DAO) designed to facilitate collaborative funding for schools through parent contributions. The system enables transparent, democratic decision-making for school funding initiatives while ensuring accountability and fair distribution of resources.

## 🎯 Core Features

### Contribution Pool Management
- **Parent Contributions**: Parents contribute STX tokens to fund school projects
- **Transparent Funding**: All contributions are recorded on-chain for transparency  
- **Pool Management**: Centralized pool for efficient resource allocation
- **Withdrawal Controls**: Secure mechanisms for fund disbursement

### Democratic Governance
- **Parent Voting**: Registered parents can vote on funding proposals
- **Proposal System**: Community-driven proposals for school improvements
- **Voting Periods**: Time-limited voting to ensure timely decisions
- **Quorum Requirements**: Minimum participation thresholds for valid decisions

## 🏗️ Smart Contract Architecture

### 1. `contribution-pool.clar`
The contribution management contract that handles:
- Parent registration and contribution tracking
- Fund collection and pool management
- Contribution limits and validation
- Fund withdrawal and allocation
- Statistical reporting and transparency

### 2. `parent-governance.clar`
The governance contract that manages:
- Proposal creation and management
- Voting mechanisms and tallying
- Parent voting power based on contributions
- Proposal execution and fund allocation
- Governance parameter management

## 💡 How It Works

### Registration & Contribution Process
1. **Parent Registration**: Parents register with the DAO providing basic information
2. **Make Contributions**: Parents contribute STX to the school funding pool
3. **Voting Power**: Contribution amounts determine voting weight in governance
4. **Transparency**: All contributions are publicly visible and verifiable

### Governance Process
1. **Proposal Creation**: Any registered parent can create funding proposals
2. **Voting Period**: Proposals enter a voting phase (configurable duration)
3. **Community Voting**: Parents vote based on their contribution weight
4. **Execution**: Approved proposals trigger fund allocation
5. **Reporting**: Results and fund usage are transparently recorded

## 🔧 Technical Specifications

### Contribution System
- **Minimum Contribution**: Configurable minimum STX amount
- **Maximum Contribution**: Optional caps to prevent concentration
- **Contribution Periods**: Ongoing or campaign-based collection
- **Refund Mechanisms**: Emergency refund capabilities

### Governance Parameters
- **Voting Duration**: Configurable proposal voting periods
- **Quorum Requirements**: Minimum participation for valid votes
- **Proposal Threshold**: Minimum contribution to create proposals
- **Execution Delay**: Safety period before proposal execution

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
# Clone and setup
git clone <repository-url>
cd ParentDAO
clarinet check

# Run tests
clarinet test

# Deploy locally
clarinet console
```

### Usage Examples

#### Register as a Parent
```clarity
(contract-call? .contribution-pool register-parent "John Doe" "Parent of Alice Doe" "alice-grade-5")
```

#### Make a Contribution
```clarity
(contract-call? .contribution-pool contribute u1000000) ;; 1 STX
```

#### Create a Funding Proposal
```clarity
(contract-call? .parent-governance create-proposal 
  "New Playground Equipment" 
  "Purchase modern playground equipment for better student recreation"
  u5000000) ;; Request 5 STX
```

#### Vote on a Proposal
```clarity
(contract-call? .parent-governance vote u1 true) ;; Vote yes on proposal #1
```

## 📊 Contract Functions

### Contribution Pool Contract
- `register-parent(name, description, child-info)` - Register as a parent
- `contribute(amount)` - Make STX contribution to the pool
- `get-parent-info(parent)` - Retrieve parent registration details
- `get-total-contributions()` - View total pool amount
- `withdraw-funds(amount, recipient)` - Admin fund withdrawal

### Governance Contract
- `create-proposal(title, description, amount)` - Create new proposal
- `vote(proposal-id, support)` - Vote on proposals
- `execute-proposal(proposal-id)` - Execute approved proposals
- `get-proposal(proposal-id)` - Retrieve proposal details
- `get-voting-power(parent)` - Check parent's voting weight

## 🔒 Security Features

- **Access Control**: Multi-level permission system
- **Contribution Validation**: Comprehensive input checking
- **Voting Integrity**: Secure voting mechanisms
- **Fund Protection**: Multiple safeguards for fund security
- **Time-based Controls**: Voting periods and execution delays

## 💰 Economic Model

### Contribution Incentives
- **Voting Power**: Contributions determine governance influence
- **Transparency**: All contributions publicly recorded
- **Recognition**: Parent contribution history maintained
- **Accountability**: Fund usage tracked and reported

### Funding Allocation
- **Democratic Process**: Community votes on fund usage
- **Transparency**: All allocations publicly recorded
- **Efficiency**: Direct fund transfers upon approval
- **Accountability**: Regular reporting on fund impact

## 🧪 Testing

Run the test suite to verify contract functionality:
```bash
clarinet test
```

Test scenarios include:
- Parent registration and contribution validation
- Proposal creation and voting mechanisms
- Fund allocation and withdrawal processes
- Governance parameter management
- Security and edge case handling

## 🚀 Deployment

### Testnet Deployment
```bash
clarinet publish --testnet
```

### Mainnet Deployment
```bash
clarinet publish --mainnet
```

## 📈 Use Cases

### School Funding Scenarios
- **Infrastructure Improvements**: Playground, library, technology upgrades
- **Educational Resources**: Books, supplies, equipment purchases
- **Extracurricular Activities**: Sports equipment, art supplies, field trips
- **Emergency Repairs**: Urgent facility maintenance and repairs

### Community Benefits
- **Democratic Decision Making**: Parents have direct say in fund usage
- **Transparency**: All transactions and decisions on-chain
- **Efficiency**: Reduced administrative overhead
- **Accountability**: Clear tracking of fund impact and results

## 📝 License

This project is licensed under the MIT License.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add comprehensive tests
5. Submit a pull request

## 📞 Support

For questions, support, or suggestions:
- Open an issue in the GitHub repository
- Join our community Discord
- Email: support@parentdao.org

## 🙏 Acknowledgments

- Stacks blockchain community
- Clarity language developers
- Open source contributors
- Parent communities worldwide

---

**Building Better Schools Together Through Blockchain Technology** 🌟