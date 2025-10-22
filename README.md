# StreetLibrary-BookExchange

A decentralized little free library network built on the Stacks blockchain, enabling inventory tracking, weather protection monitoring, and reading community coordination.

## Overview

StreetLibrary-BookExchange transforms traditional street libraries into a connected network where community members can track books, monitor library conditions, coordinate maintenance, and earn rewards for their contributions to literacy.

## Problem Statement

Traditional little free libraries face several challenges:
- No visibility into book inventory and circulation patterns
- Difficulty coordinating restocking and maintenance
- Weather damage goes unnoticed until severe
- Limited incentives for ongoing community engagement
- Disconnected libraries with no network effects

## Solution

Our blockchain-based system creates a transparent, incentivized network of street libraries with:

### Key Features

1. **Library Registry** - Map all street libraries with real-time book counts and engagement metrics
2. **Inventory Tracking** - Monitor book additions, removals, and identify popular genres
3. **Weather Protection** - Track structural integrity and coordinate timely repairs
4. **Literacy Rewards** - Token incentives for donors, builders, and volunteer curators

## Smart Contracts

### library-box-registry
Maps and manages street library locations with:
- Geographic coordinates and accessibility information
- Current book counts and capacity tracking
- Community engagement metrics
- Library status and operational conditions

### inventory-circulation-tracker
Tracks book movement and reading trends:
- Book additions with title and genre information
- Book removals and circulation patterns
- Popular genre identification
- Restocking coordination and alerts

### weatherproofing-maintenance
Monitors physical library conditions:
- Structural integrity assessments
- Water damage detection and reporting
- Maintenance request coordination
- Repair history and upgrade tracking

### literacy-support-rewards
Incentivizes community participation:
- Token rewards for book donations
- Compensation for library builders and maintainers
- Curator rewards for collection management
- Community milestone achievements

## Technology Stack

- **Blockchain**: Stacks (Bitcoin L2)
- **Smart Contracts**: Clarity
- **Development**: Clarinet
- **Testing**: Vitest

## Getting Started

### Prerequisites

```bash
# Install Clarinet
curl -L https://github.com/hirosystems/clarinet/releases/download/v2.0.0/clarinet-linux-x64.tar.gz | tar xz
```

### Installation

```bash
# Clone the repository
git clone https://github.com/bobzyemmanuel697-lang/StreetLibrary-BookExchange.git

# Navigate to project directory
cd StreetLibrary-BookExchange

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create new contract
clarinet contract new <contract-name>

# Open Clarinet console
clarinet console

# Deploy to devnet
clarinet integrate
```

## Usage Examples

### Registering a Library

```clarity
(contract-call? .library-box-registry register-library 
  u1 
  "123 Main Street" 
  u0 
  u50)
```

### Adding a Book

```clarity
(contract-call? .inventory-circulation-tracker add-book 
  u1 
  "The Great Gatsby" 
  "Fiction")
```

### Reporting Maintenance

```clarity
(contract-call? .weatherproofing-maintenance report-issue 
  u1 
  "Water damage on roof" 
  u3)
```

### Claiming Rewards

```clarity
(contract-call? .literacy-support-rewards claim-donation-reward 
  u1 
  u5)
```

## Roadmap

- **Phase 1**: Core contract deployment and testing
- **Phase 2**: Mobile app for library scanning and updates
- **Phase 3**: Integration with existing library networks
- **Phase 4**: Expanded reward mechanisms and governance
- **Phase 5**: Cross-chain library network expansion

## Contributing

We welcome contributions! Please see our contributing guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Testing

```bash
# Run all tests
npm test

# Run specific test file
npm test -- library-box-registry.test.ts

# Check contract syntax
clarinet check
```

## License

MIT License - see LICENSE file for details

## Community

- **Discord**: [Join our community](#)
- **Twitter**: [@StreetLibraryDAO](#)
- **Forum**: [discussions.streetlibrary.xyz](#)

## Acknowledgments

- Inspired by the global Little Free Library movement
- Built on Stacks blockchain infrastructure
- Supported by community literacy advocates

## Contact

For questions and support:
- GitHub Issues: [Create an issue](https://github.com/bobzyemmanuel697-lang/StreetLibrary-BookExchange/issues)
- Email: support@streetlibrary.xyz

---

**Making literacy accessible, one block(chain) at a time.**
