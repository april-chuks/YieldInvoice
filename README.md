# YieldInvoice

A smart contract protocol for the Stacks blockchain that enables invoice creation, payment escrow, and automated yield distribution between payers and payees during the settlement period.

## Overview

YieldInvoice transforms traditional invoicing by allowing escrowed payments to earn yield while awaiting settlement. When a payer funds an invoice, the amount is held in escrow and can accrue yield through integrated protocols. Upon settlement, both the payee and payer benefit from the generated yield, creating a win-win financial arrangement.

## Features

- **Invoice Creation**: Payees can create invoices with specified amounts and descriptions
- **Escrow System**: Payments are securely held in the contract until settlement
- **Yield Generation**: Escrowed funds can accrue yield during the holding period
- **Dual Reward Distribution**: Yield is split between payer (30%) and payee (70%)
- **Invoice Lifecycle Management**: Track invoices through pending, paid, settled, and cancelled states
- **User Statistics**: Comprehensive tracking of user activity and earnings
- **Protocol Fees**: Configurable fee structure (default 1%) for protocol sustainability
- **Access Control**: Role-based permissions for invoice operations

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Epoch**: Latest

### Contract Architecture

#### Data Structures

**Invoice Structure**
```clarity
{
  payee: principal,
  payer: (optional principal),
  amount: uint,
  status: uint,
  created-at: uint,
  paid-at: (optional uint),
  settled-at: (optional uint),
  description: (string-ascii 256),
  escrowed-amount: uint,
  initial-yield: uint
}
```

**Yield Balance Structure**
```clarity
{
  total-yield: uint,
  payer-yield: uint,
  payee-yield: uint,
  last-updated: uint
}
```

**User Statistics Structure**
```clarity
{
  invoices-created: uint,
  invoices-paid: uint,
  total-earned: uint,
  total-yield-earned: uint
}
```

#### Invoice Status States

- **Pending (0)**: Invoice created, awaiting payment
- **Paid (1)**: Invoice paid, funds in escrow, accruing yield
- **Settled (2)**: Invoice settled, funds distributed
- **Cancelled (3)**: Invoice cancelled by payee

#### Yield Distribution

- **Payer Share**: 30% (3000 basis points)
- **Payee Share**: 70% (7000 basis points)
- **Protocol Fee**: 1% of principal amount (configurable, max 10%)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (for testing and deployment scripts)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd YieldInvoice
```

2. Navigate to the contract directory:
```bash
cd YieldInvoice_contract
```

3. Verify the contract:
```bash
clarinet check
```

4. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating an Invoice

```clarity
;; Create an invoice for 1000 STX
(contract-call? .YieldInvoice create-invoice u1000000000 "Professional services - Q1 2024")
```

### Paying an Invoice

```clarity
;; Pay invoice with ID 1
(contract-call? .YieldInvoice pay-invoice u1)
```

### Accruing Yield

```clarity
;; Accrue 50 STX yield to invoice 1
(contract-call? .YieldInvoice accrue-yield u1 u50000000)
```

### Settling an Invoice

```clarity
;; Settle invoice 1 (only callable by payee)
(contract-call? .YieldInvoice settle-invoice u1)
```

### Cancelling an Invoice

```clarity
;; Cancel unpaid invoice 1 (only callable by payee)
(contract-call? .YieldInvoice cancel-invoice u1)
```

### Querying Invoice Information

```clarity
;; Get invoice details
(contract-call? .YieldInvoice get-invoice u1)

;; Get yield balance for an invoice
(contract-call? .YieldInvoice get-yield-balance u1)

;; Get user statistics
(contract-call? .YieldInvoice get-user-stats 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Contract Functions Documentation

### Public Functions

#### create-invoice
```clarity
(define-public (create-invoice (amount uint) (description (string-ascii 256)))
```
Creates a new invoice with the specified amount and description.

**Parameters:**
- `amount`: Invoice amount in microSTX (must be greater than 0)
- `description`: Invoice description (max 256 ASCII characters)

**Returns:** Invoice ID (uint)

**Access:** Anyone can create an invoice (they become the payee)

---

#### pay-invoice
```clarity
(define-public (pay-invoice (invoice-id uint))
```
Pays a pending invoice and escrows the funds in the contract.

**Parameters:**
- `invoice-id`: ID of the invoice to pay

**Returns:** `(ok true)` on success

**Access:** Anyone can pay a pending invoice (they become the payer)

**Effects:** Transfers STX from caller to contract, updates invoice status to paid

---

#### accrue-yield
```clarity
(define-public (accrue-yield (invoice-id uint) (yield-amount uint))
```
Records yield accrual for a paid invoice and distributes it according to the defined percentages.

**Parameters:**
- `invoice-id`: ID of the invoice
- `yield-amount`: Amount of yield to accrue in microSTX

**Returns:** `(ok true)` on success

**Access:** Anyone (in production, should be restricted to yield protocol integration)

**Note:** This is a simulation function. In a production environment, this would integrate with actual yield-generating protocols like StackingDAO or similar.

---

#### settle-invoice
```clarity
(define-public (settle-invoice (invoice-id uint))
```
Settles a paid invoice, distributing the principal amount (minus protocol fee) and accrued yield to the payee, and the payer's yield share back to the payer.

**Parameters:**
- `invoice-id`: ID of the invoice to settle

**Returns:** `(ok true)` on success

**Access:** Only the payee can settle their invoice

**Effects:**
- Transfers principal amount (minus 1% protocol fee) + payee yield share to payee
- Transfers payer yield share to payer
- Updates invoice status to settled

---

#### cancel-invoice
```clarity
(define-public (cancel-invoice (invoice-id uint))
```
Cancels a pending (unpaid) invoice.

**Parameters:**
- `invoice-id`: ID of the invoice to cancel

**Returns:** `(ok true)` on success

**Access:** Only the payee can cancel their invoice

**Restrictions:** Only pending invoices can be cancelled

---

#### set-protocol-fee
```clarity
(define-public (set-protocol-fee (new-fee uint))
```
Updates the protocol fee percentage.

**Parameters:**
- `new-fee`: New fee in basis points (100 = 1%, maximum 1000 = 10%)

**Returns:** `(ok true)` on success

**Access:** Contract owner only

---

### Read-Only Functions

#### get-invoice
```clarity
(define-read-only (get-invoice (invoice-id uint))
```
Retrieves complete invoice details.

**Returns:** Invoice data structure or none if not found

---

#### get-yield-balance
```clarity
(define-read-only (get-yield-balance (invoice-id uint))
```
Retrieves yield balance information for an invoice.

**Returns:** Yield balance data structure or none if not found

---

#### get-user-stats
```clarity
(define-read-only (get-user-stats (user principal))
```
Retrieves statistics for a specific user.

**Returns:** User statistics data structure or none if not found

---

#### get-invoice-nonce
```clarity
(define-read-only (get-invoice-nonce)
```
Gets the current invoice counter (total invoices created).

**Returns:** Current nonce value (uint)

---

#### get-total-yield-earned
```clarity
(define-read-only (get-total-yield-earned)
```
Gets the total yield earned across all invoices.

**Returns:** Total yield amount in microSTX

---

#### get-protocol-fee
```clarity
(define-read-only (get-protocol-fee)
```
Gets the current protocol fee percentage.

**Returns:** Fee percentage in basis points (100 = 1%)

---

#### is-payee
```clarity
(define-read-only (is-payee (invoice-id uint) (user principal))
```
Checks if a user is the payee of an invoice.

**Returns:** `(ok true)` if user is payee, `(ok false)` otherwise

---

#### is-payer
```clarity
(define-read-only (is-payer (invoice-id uint) (user principal))
```
Checks if a user is the payer of an invoice.

**Returns:** `(ok true)` if user is payer, `(ok false)` otherwise

---

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `YieldInvoice_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
cd YieldInvoice_contract
clarinet integrate
```

3. Verify deployment:
```bash
clarinet console
```

### Mainnet Deployment

1. Review and configure mainnet settings in `YieldInvoice_contract/settings/Mainnet.toml`

2. Ensure thorough testing on testnet before mainnet deployment

3. Deploy with Clarinet:
```bash
clarinet deploy --mainnet
```

4. Verify contract deployment on Stacks Explorer

### Post-Deployment Configuration

After deployment, the contract owner may want to:

1. Adjust protocol fee if needed using `set-protocol-fee`
2. Document the contract address for frontend integration
3. Set up monitoring for contract events and transactions

## Security Notes

### Access Control

- **Invoice Creation**: Open to all users (they become the payee)
- **Payment**: Open to all users for pending invoices (they become the payer)
- **Settlement**: Restricted to the invoice payee only
- **Cancellation**: Restricted to the invoice payee, only for pending invoices
- **Fee Configuration**: Restricted to contract owner

### Important Considerations

1. **Yield Accrual**: The `accrue-yield` function is currently open and serves as a simulation. In production, this should be restricted to authorized yield protocol contracts or oracles.

2. **No Refunds**: Once an invoice is paid, only the payee can settle it. There is no refund mechanism for payers. Consider implementing dispute resolution in future versions.

3. **Protocol Fee**: Capped at 10% maximum to prevent excessive fees. Current default is 1%.

4. **Integer Arithmetic**: All calculations use integer arithmetic. Be aware of rounding when dealing with yield distributions.

5. **Escrow Security**: Funds are held in the contract principal and can only be released through the settlement process by the designated payee.

### Error Codes

- `u100`: Owner-only operation
- `u101`: Invoice not found
- `u102`: Unauthorized access
- `u103`: Invoice already paid
- `u104`: Invoice already settled
- `u105`: Insufficient amount
- `u106`: Invalid status for operation
- `u107`: Invalid recipient

### Best Practices

1. **Always verify invoice details** before paying, especially the payee address and amount
2. **Monitor yield accrual** regularly to ensure expected returns
3. **Settle invoices promptly** once services/goods are delivered
4. **Keep track of invoice IDs** for your transactions
5. **Test thoroughly** on testnet before mainnet operations

### Known Limitations

1. **Yield Integration**: Current implementation simulates yield accrual. Production deployment requires integration with actual yield-generating protocols on Stacks.

2. **No Partial Payments**: Invoices must be paid in full; partial payments are not supported.

3. **No Invoice Modification**: Once created, invoice amounts and descriptions cannot be modified. Cancel and recreate if changes are needed.

4. **Block Height Timestamps**: Uses block height instead of actual timestamps for record-keeping.

## Future Enhancements

Potential improvements for future versions:

- Integration with real yield protocols (StackingDAO, etc.)
- Partial payment support
- Invoice modification capabilities
- Dispute resolution mechanism
- Multi-token support beyond STX
- Automated settlement options
- Invoice templates and recurring invoices
- Enhanced analytics and reporting

## License

This project's license should be specified by the project maintainers.

## Contributing

Contributions are welcome. Please ensure all tests pass and follow the existing code style.

## Support

For issues, questions, or contributions, please open an issue in the project repository.
