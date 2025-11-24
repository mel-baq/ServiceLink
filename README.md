# ServiceLink

A generalized escrow contract for service providers, securing tokenized payments and enabling clear on-chain dispute resolution mechanisms.

## Overview

ServiceLink is a Clarity smart contract deployed on the Stacks blockchain that facilitates secure payments between clients and service providers. It holds funds in escrow until service completion, with built-in dispute resolution mechanisms to protect both parties.

## Features

- **Secure Escrow**: STX tokens are locked in the contract until service completion or dispute resolution
- **Dispute Resolution**: Built-in arbitration system for handling disagreements between parties
- **Mutual Cancellation**: Both parties can agree to cancel an escrow through a voting mechanism
- **Provider Refunds**: Service providers can initiate refunds if unable to fulfill services
- **Transparent Status Tracking**: On-chain status updates for all escrow states
- **Configurable Arbiter**: Contract owner can designate an arbiter for dispute resolution

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Token**: STX (native Stacks token)

### Escrow States

| Status | Value | Description |
|--------|-------|-------------|
| ACTIVE | 1 | Escrow created, funds locked |
| COMPLETED | 2 | Service delivered, funds released to provider |
| REFUNDED | 3 | Funds returned to client |
| DISPUTED | 4 | Dispute initiated, awaiting resolution |
| RESOLVED | 5 | Dispute resolved by arbiter |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller not authorized for this action |
| u101 | ERR-ESCROW-NOT-FOUND | Escrow ID does not exist |
| u102 | ERR-INVALID-STATUS | Escrow is not in the required status |
| u103 | ERR-INSUFFICIENT-FUNDS | Insufficient funds for operation |
| u104 | ERR-TRANSFER-FAILED | STX transfer failed |
| u105 | ERR-INVALID-AMOUNT | Invalid escrow amount (must be > 0) |
| u106 | ERR-SELF-ESCROW | Cannot create escrow with self |
| u107 | ERR-DISPUTE-EXISTS | Dispute already exists for this escrow |
| u108 | ERR-NO-DISPUTE | No dispute exists for this escrow |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/ServiceLink.git
cd ServiceLink
```

2. Install dependencies:
```bash
cd ServiceLink_contract
npm install
```

3. Run tests:
```bash
clarinet test
```

4. Start local development console:
```bash
clarinet console
```

## Usage Examples

### Creating an Escrow

A client creates an escrow to pay a service provider:

```clarity
(contract-call? .ServiceLink create-escrow
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; provider address
    u1000000                                      ;; amount in microSTX (1 STX)
    u"Website development project"                ;; description
)
```

### Completing an Escrow

After service delivery, the client releases funds:

```clarity
(contract-call? .ServiceLink complete-escrow u0)  ;; escrow-id
```

### Initiating a Refund

Provider initiates a refund if unable to complete service:

```clarity
(contract-call? .ServiceLink refund-escrow u0)    ;; escrow-id
```

### Filing a Dispute

Either party can initiate a dispute:

```clarity
(contract-call? .ServiceLink initiate-dispute
    u0                                            ;; escrow-id
    u"Service not delivered as specified"         ;; reason
)
```

### Resolving a Dispute

Arbiter resolves the dispute:

```clarity
(contract-call? .ServiceLink resolve-dispute
    u0                                            ;; escrow-id
    true                                          ;; release-to-provider (true/false)
    u"Provider fulfilled obligations"             ;; resolution notes
)
```

### Mutual Cancellation

Both parties vote to cancel:

```clarity
;; Client votes
(contract-call? .ServiceLink vote-cancel u0)

;; Provider votes (triggers refund when both have voted)
(contract-call? .ServiceLink vote-cancel u0)
```

### Reading Escrow Data

```clarity
;; Get escrow details
(contract-call? .ServiceLink get-escrow u0)

;; Get dispute details
(contract-call? .ServiceLink get-dispute u0)

;; Check if escrow is active
(contract-call? .ServiceLink is-escrow-active u0)

;; Get status name
(contract-call? .ServiceLink get-escrow-status-name u0)

;; Get total escrow count
(contract-call? .ServiceLink get-escrow-count)

;; Get current arbiter
(contract-call? .ServiceLink get-arbiter)
```

## Contract Functions

### Public Functions

#### create-escrow
```clarity
(define-public (create-escrow (provider principal) (amount uint) (description (string-utf8 256))))
```
Creates a new escrow agreement. Transfers STX from the client to the contract.

**Parameters:**
- `provider`: Principal address of the service provider
- `amount`: Amount in microSTX to escrow
- `description`: Service description (max 256 UTF-8 characters)

**Returns:** Escrow ID (uint)

---

#### complete-escrow
```clarity
(define-public (complete-escrow (escrow-id uint)))
```
Releases escrowed funds to the provider. Only callable by the client.

**Parameters:**
- `escrow-id`: ID of the escrow to complete

---

#### refund-escrow
```clarity
(define-public (refund-escrow (escrow-id uint)))
```
Returns escrowed funds to the client. Only callable by the provider.

**Parameters:**
- `escrow-id`: ID of the escrow to refund

---

#### initiate-dispute
```clarity
(define-public (initiate-dispute (escrow-id uint) (reason (string-utf8 512))))
```
Opens a dispute for an active escrow. Callable by client or provider.

**Parameters:**
- `escrow-id`: ID of the escrow to dispute
- `reason`: Reason for the dispute (max 512 UTF-8 characters)

---

#### resolve-dispute
```clarity
(define-public (resolve-dispute (escrow-id uint) (release-to-provider bool) (resolution (string-utf8 512))))
```
Resolves a dispute by releasing funds to either party. Only callable by the arbiter.

**Parameters:**
- `escrow-id`: ID of the disputed escrow
- `release-to-provider`: If true, funds go to provider; if false, funds go to client
- `resolution`: Resolution explanation (max 512 UTF-8 characters)

---

#### vote-cancel
```clarity
(define-public (vote-cancel (escrow-id uint)))
```
Votes to cancel an escrow. When both client and provider vote, funds are refunded to the client.

**Parameters:**
- `escrow-id`: ID of the escrow to cancel

---

#### set-arbiter
```clarity
(define-public (set-arbiter (new-arbiter principal)))
```
Updates the arbiter address. Only callable by the contract owner.

**Parameters:**
- `new-arbiter`: Principal address of the new arbiter

### Read-Only Functions

#### get-escrow
```clarity
(define-read-only (get-escrow (escrow-id uint)))
```
Returns escrow details including client, provider, amount, status, description, and timestamps.

---

#### get-dispute
```clarity
(define-read-only (get-dispute (escrow-id uint)))
```
Returns dispute details including reason, initiator, votes, and resolution.

---

#### get-escrow-count
```clarity
(define-read-only (get-escrow-count))
```
Returns the total number of escrows created.

---

#### get-arbiter
```clarity
(define-read-only (get-arbiter))
```
Returns the current arbiter's principal address.

---

#### is-escrow-active
```clarity
(define-read-only (is-escrow-active (escrow-id uint)))
```
Returns true if the escrow status is ACTIVE.

---

#### get-escrow-status-name
```clarity
(define-read-only (get-escrow-status-name (escrow-id uint)))
```
Returns the status name as a string ("active", "completed", "refunded", "disputed", "resolved").

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Devnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply --deployment-plan-path deployments/default.devnet-plan.yaml
```

### Mainnet Deployment

1. Ensure you have sufficient STX for deployment fees

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deployments apply --deployment-plan-path deployments/default.mainnet-plan.yaml
```

### Post-Deployment

1. Verify the contract on the Stacks Explorer
2. Set the arbiter if different from contract owner:
```clarity
(contract-call? .ServiceLink set-arbiter 'SP_ARBITER_ADDRESS)
```

## Testing

Run the test suite:

```bash
cd ServiceLink_contract
clarinet test
```

Run tests with coverage:

```bash
clarinet test --coverage
```

Run specific test file:

```bash
clarinet test tests/ServiceLink.test.ts
```

## Security Considerations

### Access Control
- Only clients can complete their own escrows
- Only providers can initiate refunds on their escrows
- Only the designated arbiter can resolve disputes
- Only the contract owner can change the arbiter

### Trust Assumptions
- The arbiter is trusted to make fair decisions in disputes
- The contract owner is trusted to set an appropriate arbiter

### Best Practices for Users

1. **Verify Addresses**: Double-check provider addresses before creating escrows
2. **Use Descriptive Descriptions**: Include clear service terms in the description field
3. **Document Off-Chain**: Keep records of agreements outside the blockchain
4. **Monitor Escrows**: Track escrow status using read-only functions

### Known Limitations

- No partial refunds or releases; escrow amounts are transferred in full
- No time-based automatic releases or refunds
- Description length limited to 256 UTF-8 characters
- Dispute reason limited to 512 UTF-8 characters
- Single arbiter model (no multi-sig arbitration)

### Audit Recommendations

Before mainnet deployment, consider:
- Professional smart contract audit
- Extensive testnet testing
- Community review of contract logic

## License

This project is open source. Please check the repository for license details.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the repository.

## Support

For questions and support, please open an issue in the GitHub repository.
