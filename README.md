A blockchain-based digital library platform that leverages NFT technology to manage member subscriptions and book access rights. Members receive unique membership tokens that grant them access to a curated collection of digital books.

## Overview

This smart contract system provides:

- **NFT-Based Memberships**: Each subscription is represented as a unique, transferable NFT
- **Tiered Access Levels**: Bronze, Silver, Gold, and Platinum membership tiers with varying benefits
- **Digital Book Catalog**: On-chain registry of available books with metadata and access requirements
- **Access Control**: Automated verification of reading rights based on membership status
- **Membership Management**: Renewal, upgrade, and transfer capabilities
- **Revenue Tracking**: Transparent fee collection and distribution

## Features

### Membership System
- Mint membership NFTs with different tier levels
- Time-based subscription periods (30, 90, 180, 365 days)
- Automatic expiration tracking
- Membership upgrades and renewals
- Transfer memberships between users

### Book Management
- Add books to the library catalog
- Set access tier requirements per book
- Track book metadata (title, author, ISBN, category)
- Enable/disable book availability
- Monitor book access statistics

### Access Control
- Validate membership status before granting access
- Check tier-level permissions
- Log reading sessions
- Track user reading history

## Contract Structure

The main contract handles:
- Membership NFT minting and tracking
- Subscription management and validation
- Book catalog maintenance
- Access verification and logging
- Administrative functions

## Membership Tiers

- **Bronze**: Access to basic collection (1-500 books)
- **Silver**: Access to expanded collection (1-2000 books)
- **Gold**: Access to premium collection (1-5000 books)
- **Platinum**: Unlimited access to entire library

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for deployment

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local console
clarinet console
```

## Usage Examples

### Mint Membership
```clarity
(contract-call? .tokenized-library mint-membership u2 u90)
;; Mints Silver tier membership for 90 days
```

### Add Book
```clarity
(contract-call? .tokenized-library add-book 
  "The Blockchain Revolution" 
  "Alex Wright" 
  "ISBN-123456789" 
  "Technology" 
  u2)
;; Adds book requiring Silver tier access
```

### Verify Access
```clarity
(contract-call? .tokenized-library check-book-access u1 u5)
;; Checks if membership #1 can access book #5
```

## Security Considerations

- Only contract owner can add books
- Memberships are non-fungible and unique
- Access verification prevents unauthorized reading
- Automatic expiration prevents expired access

## Future Enhancements

- Author royalty distribution
- Lending mechanisms between members
- Reading rewards and loyalty points
- Community-driven book additions
- Cross-library partnerships

## License

MIT License
