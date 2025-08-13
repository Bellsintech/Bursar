# Bursar Smart Contract

**Treasury and Financial Administration for Tax Compliance Operations**

Bursar is a comprehensive smart contract built on the Stacks blockchain using the Clarity language. It serves as a financial administrator and treasury manager for tax compliance ecosystems, providing secure fund management, escrow services, and payment processing capabilities.

## Overview

The Bursar contract is designed to complement tax reporting systems by handling all financial aspects of tax compliance operations. It provides a secure, auditable, and automated way to manage company treasuries, process payments for tax services, and handle escrow arrangements between parties.

## Core Features

### Treasury Management
- **Company Balances**: Individual treasury accounts for each company with separate available and reserved fund tracking
- **Deposit/Withdrawal**: Secure fund management with configurable limits and authorization controls
- **Multi-signature Support**: Optional multi-signature requirements for enhanced security
- **Withdrawal Limits**: Configurable daily/periodic withdrawal limits with cooling-off periods

### Escrow Services
- **Secure Holdings**: Create escrow accounts for conditional fund releases
- **Time-based Expiration**: Automatic fund release after specified time periods
- **Conditional Releases**: Support for complex release conditions
- **Multi-party Support**: Depositor, beneficiary, and optional arbiter roles

### Payment Processing
- **Service Payments**: Direct payment processing for tax preparation and filing services
- **Fee Management**: Configurable fee schedules for different operation types
- **Payment Tracking**: Comprehensive audit trail for all financial transactions
- **Reference Linking**: Connect payments to specific tax documents or services

### Security & Authorization
- **Role-based Access**: Multiple authorization levels including owners, admins, and authorized contracts
- **Emergency Controls**: Pause functionality and emergency withdrawal capabilities
- **Contract Authorization**: Allow trusted contracts to perform treasury operations
- **Status Management**: Treasury-wide status controls (active/locked/emergency)

## Contract Architecture

### Data Structures

**Company Balances**
```clarity
{
  available-balance: uint,
  reserved-balance: uint,
  total-deposited: uint,
  total-withdrawn: uint,
  last-activity: uint,
  status: string-ascii
}
```

**Payment Records**
```clarity
{
  from: principal,
  to: principal,
  amount: uint,
  purpose: string-ascii,
  status: string-ascii,
  created-at: uint,
  completed-at: optional uint,
  reference-id: optional uint,
  metadata: string-ascii
}
```

**Escrow Accounts**
```clarity
{
  depositor: principal,
  beneficiary: principal,
  amount: uint,
  purpose: string-ascii,
  status: string-ascii,
  created-at: uint,
  expires-at: uint,
  release-conditions: string-ascii,
  released-at: optional uint,
  arbiter: optional principal
}
```

## Key Functions

### Treasury Operations

**Setup Company Treasury**
```clarity
(setup-company-treasury company-id withdrawal-limit authorized-signers requires-multi-sig)
```
Initialize treasury settings for a company including withdrawal limits and authorized signers.

**Deposit Funds**
```clarity
(deposit-funds company-id amount)
```
Add STX tokens to a company's treasury balance.

**Withdraw Funds**
```clarity
(withdraw-funds company-id amount purpose)
```
Remove funds from company treasury with proper authorization and limit checks.

### Escrow Management

**Create Escrow**
```clarity
(create-escrow beneficiary amount purpose expires-in-blocks release-conditions)
```
Establish an escrow account with specified conditions and expiration.

**Release Escrow**
```clarity
(release-escrow escrow-id)
```
Release escrowed funds to the beneficiary when conditions are met.

### Payment Processing

**Process Tax Payment**
```clarity
(process-tax-payment company-id service-provider amount tax-document-id service-type)
```
Process payments for tax services with automatic fee calculation and deduction.

**Set Fee Schedule**
```clarity
(set-fee-schedule operation-type base-fee percentage-fee minimum-fee maximum-fee)
```
Configure fee structures for different types of operations.

## Security Model

### Authorization Levels

1. **Contract Owner**: Full administrative control including emergency functions
2. **Company Admins**: Management of company-specific treasury operations
3. **Authorized Signers**: Designated individuals who can perform treasury operations
4. **Authorized Contracts**: Trusted smart contracts that can trigger payments

### Safety Mechanisms

- **Input Validation**: All parameters are validated before processing
- **Balance Verification**: Ensures sufficient funds before any transfer
- **Access Control**: Multi-layered authorization system
- **Emergency Pause**: Ability to halt all operations in case of issues
- **Withdrawal Limits**: Configurable limits to prevent unauthorized large withdrawals
- **Time-based Controls**: Cooling-off periods between large operations

## Usage Examples

### Basic Treasury Setup
```clarity
;; Initialize company treasury
(contract-call? .bursar setup-company-treasury 
  'ST1COMPANY 
  u5000000  ;; 5 STX withdrawal limit
  (list 'ST1SIGNER1 'ST1SIGNER2) 
  false)    ;; No multi-sig required

;; Deposit initial funds
(contract-call? .bursar deposit-funds 'ST1COMPANY u10000000)
```

### Escrow for Tax Services
```clarity
;; Create escrow for tax preparation
(contract-call? .bursar create-escrow
  'ST1TAXPREPARER
  u2000000
  "Annual Tax Preparation"
  u2016    ;; 2 weeks expiration
  "Release upon completion of tax documents")

;; Release escrow after service completion
(contract-call? .bursar release-escrow u1)
```

### Automated Service Payments
```clarity
;; Set fee schedule for W-2 generation
(contract-call? .bursar set-fee-schedule
  "W2_GENERATION"
  u50000   ;; Base fee: 0.05 STX
  u250     ;; 2.5% percentage fee
  u10000   ;; Minimum: 0.01 STX
  u500000) ;; Maximum: 0.5 STX

;; Process payment for tax service
(contract-call? .bursar process-tax-payment
  'ST1COMPANY
  'ST1TAXPREPARER
  u1000000  ;; 1 STX
  u123      ;; Tax document ID
  "W2_GENERATION")
```

## Integration with Tax Systems

The Bursar contract is designed to integrate seamlessly with tax reporting systems:

- **TaxReporter Integration**: Direct payment processing for tax document generation and filing
- **Service Provider Payments**: Automated payments to tax professionals and service providers
- **Compliance Tracking**: Link all financial transactions to specific tax documents and services
- **Audit Trail**: Comprehensive record-keeping for regulatory compliance

## Error Codes

| Code | Description |
|------|-------------|
| u300 | ERR_UNAUTHORIZED |
| u301 | ERR_INSUFFICIENT_FUNDS |
| u302 | ERR_INVALID_AMOUNT |
| u303 | ERR_INVALID_RECIPIENT |
| u304 | ERR_ESCROW_NOT_FOUND |
| u305 | ERR_ESCROW_ALREADY_RELEASED |
| u306 | ERR_ESCROW_NOT_EXPIRED |
| u307 | ERR_PAYMENT_NOT_FOUND |
| u308 | ERR_INVALID_STATUS |
| u309 | ERR_CONTRACT_NOT_AUTHORIZED |
| u310 | ERR_TREASURY_LOCKED |
| u311 | ERR_INVALID_PERIOD |
| u312 | ERR_BUDGET_EXCEEDED |

