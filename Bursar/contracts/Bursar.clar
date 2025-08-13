;; Bursar Smart Contract
;; Treasury and financial administration for tax compliance operations
;; Manages funds, escrow, payments, and financial workflows for the TaxReporter ecosystem

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_INSUFFICIENT_FUNDS (err u301))
(define-constant ERR_INVALID_AMOUNT (err u302))
(define-constant ERR_INVALID_RECIPIENT (err u303))
(define-constant ERR_ESCROW_NOT_FOUND (err u304))
(define-constant ERR_ESCROW_ALREADY_RELEASED (err u305))
(define-constant ERR_ESCROW_NOT_EXPIRED (err u306))
(define-constant ERR_PAYMENT_NOT_FOUND (err u307))
(define-constant ERR_INVALID_STATUS (err u308))
(define-constant ERR_CONTRACT_NOT_AUTHORIZED (err u309))
(define-constant ERR_TREASURY_LOCKED (err u310))
(define-constant ERR_INVALID_PERIOD (err u311))
(define-constant ERR_BUDGET_EXCEEDED (err u312))

;; Treasury status constants
(define-constant TREASURY_ACTIVE "active")
(define-constant TREASURY_LOCKED "locked")
(define-constant TREASURY_EMERGENCY "emergency")

;; Payment status constants
(define-constant PAYMENT_PENDING "pending")
(define-constant PAYMENT_COMPLETED "completed")
(define-constant PAYMENT_FAILED "failed")
(define-constant PAYMENT_CANCELLED "cancelled")

;; Escrow status constants
(define-constant ESCROW_ACTIVE "active")
(define-constant ESCROW_RELEASED "released")
(define-constant ESCROW_REFUNDED "refunded")
(define-constant ESCROW_EXPIRED "expired")

;; Data Variables
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var treasury-status (string-ascii 20) TREASURY_ACTIVE)
(define-data-var payment-id-nonce uint u0)
(define-data-var escrow-id-nonce uint u0)
(define-data-var budget-period-nonce uint u0)
(define-data-var tax-reporter-contract (optional principal) none)
(define-data-var emergency-contact principal CONTRACT_OWNER)
(define-data-var treasury-reserve uint u0)
(define-data-var minimum-reserve uint u1000000) ;; 1 STX minimum reserve

;; Data Maps

;; Treasury balances by company
(define-map company-balances
  { company-id: principal }
  {
    available-balance: uint,
    reserved-balance: uint,
    total-deposited: uint,
    total-withdrawn: uint,
    last-activity: uint,
    status: (string-ascii 20)
  }
)

;; Payment records
(define-map payments
  { payment-id: uint }
  {
    from: principal,
    to: principal,
    amount: uint,
    purpose: (string-ascii 100),
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint),
    reference-id: (optional uint), ;; Link to tax document or other reference
    metadata: (string-ascii 500)
  }
)

;; Escrow accounts
(define-map escrow-accounts
  { escrow-id: uint }
  {
    depositor: principal,
    beneficiary: principal,
    amount: uint,
    purpose: (string-ascii 100),
    status: (string-ascii 20),
    created-at: uint,
    expires-at: uint,
    release-conditions: (string-ascii 500),
    released-at: (optional uint),
    arbiter: (optional principal)
  }
)

;; Budget allocations by period
(define-map budget-periods
  { period-id: uint }
  {
    company-id: principal,
    period-name: (string-ascii 50),
    total-budget: uint,
    allocated-amount: uint,
    spent-amount: uint,
    start-block: uint,
    end-block: uint,
    created-by: principal,
    status: (string-ascii 20)
  }
)

;; Authorized contracts for treasury operations
(define-map authorized-contracts
  { contract-address: principal }
  {
    contract-name: (string-ascii 50),
    permissions: (list 10 (string-ascii 20)),
    authorized-by: principal,
    authorized-at: uint,
    is-active: bool
  }
)

;; Fee schedules for different operations
(define-map fee-schedules
  { operation-type: (string-ascii 30) }
  {
    base-fee: uint,
    percentage-fee: uint, ;; In basis points (1/100th of a percent)
    minimum-fee: uint,
    maximum-fee: uint,
    last-updated: uint,
    updated-by: principal
  }
)

;; Company treasury settings
(define-map company-treasury-settings
  { company-id: principal }
  {
    auto-pay-enabled: bool,
    withdrawal-limit: uint,
    withdrawal-period: uint, ;; In blocks
    last-withdrawal: uint,
    authorized-signers: (list 5 principal),
    requires-multi-sig: bool,
    notification-threshold: uint
  }
)

;; Multi-signature transaction proposals
(define-map multisig-proposals
  { proposal-id: uint }
  {
    company-id: principal,
    proposer: principal,
    operation-type: (string-ascii 30),
    amount: uint,
    recipient: principal,
    purpose: (string-ascii 200),
    signatures: (list 5 principal),
    required-signatures: uint,
    created-at: uint,
    expires-at: uint,
    executed: bool
  }
)

;; Read-only functions

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

(define-read-only (get-treasury-status)
  (var-get treasury-status)
)

(define-read-only (get-company-balance (company-id principal))
  (map-get? company-balances { company-id: company-id })
)

(define-read-only (get-payment (payment-id uint))
  (map-get? payments { payment-id: payment-id })
)

(define-read-only (get-escrow-account (escrow-id uint))
  (map-get? escrow-accounts { escrow-id: escrow-id })
)

(define-read-only (get-budget-period (period-id uint))
  (map-get? budget-periods { period-id: period-id })
)

(define-read-only (get-fee-schedule (operation-type (string-ascii 30)))
  (map-get? fee-schedules { operation-type: operation-type })
)

(define-read-only (get-company-treasury-settings (company-id principal))
  (map-get? company-treasury-settings { company-id: company-id })
)

(define-read-only (is-contract-authorized (contract-address principal))
  (default-to false (get is-active (map-get? authorized-contracts { contract-address: contract-address })))
)

(define-read-only (calculate-fee (operation-type (string-ascii 30)) (amount uint))
  (match (map-get? fee-schedules { operation-type: operation-type })
    fee-data (let
      (
        (base-fee (get base-fee fee-data))
        (percentage-fee (get percentage-fee fee-data))
        (min-fee (get minimum-fee fee-data))
        (max-fee (get maximum-fee fee-data))
        (calculated-fee (+ base-fee (/ (* amount percentage-fee) u10000)))
      )
      (if (< calculated-fee min-fee)
        min-fee
        (if (> calculated-fee max-fee)
          max-fee
          calculated-fee
        )
      )
    )
    u0
  )
)

(define-read-only (get-available-balance (company-id principal))
  (default-to u0 (get available-balance (map-get? company-balances { company-id: company-id })))
)

(define-read-only (get-total-balance (company-id principal))
  (match (map-get? company-balances { company-id: company-id })
    balance-data (+ (get available-balance balance-data) (get reserved-balance balance-data))
    u0
  )
)

;; Private functions

(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

(define-private (is-authorized-caller (company-id principal))
  (or 
    (is-contract-owner)
    (is-eq tx-sender company-id)
    (is-authorized-signer company-id tx-sender)
    (is-contract-authorized tx-sender)
  )
)

(define-private (is-authorized-signer (company-id principal) (signer principal))
  (match (map-get? company-treasury-settings { company-id: company-id })
    settings (is-some (index-of (get authorized-signers settings) signer))
    false
  )
)

(define-private (generate-payment-id)
  (let ((new-id (+ (var-get payment-id-nonce) u1)))
    (var-set payment-id-nonce new-id)
    new-id
  )
)

(define-private (generate-escrow-id)
  (let ((new-id (+ (var-get escrow-id-nonce) u1)))
    (var-set escrow-id-nonce new-id)
    new-id
  )
)

(define-private (generate-budget-period-id)
  (let ((new-id (+ (var-get budget-period-nonce) u1)))
    (var-set budget-period-nonce new-id)
    new-id
  )
)

(define-private (update-company-balance (company-id principal) (amount-change int) (is-withdrawal bool))
  (let 
    (
      (current-balance (default-to 
        { available-balance: u0, reserved-balance: u0, total-deposited: u0, total-withdrawn: u0, last-activity: u0, status: "active" }
        (map-get? company-balances { company-id: company-id })
      ))
    )
    (if is-withdrawal
      (map-set company-balances
        { company-id: company-id }
        (merge current-balance {
          available-balance: (- (get available-balance current-balance) (to-uint (- amount-change))),
          total-withdrawn: (+ (get total-withdrawn current-balance) (to-uint (- amount-change))),
          last-activity: stacks-block-height
        })
      )
      (map-set company-balances
        { company-id: company-id }
        (merge current-balance {
          available-balance: (+ (get available-balance current-balance) (to-uint amount-change)),
          total-deposited: (+ (get total-deposited current-balance) (to-uint amount-change)),
          last-activity: stacks-block-height
        })
      )
    )
  )
)

;; Public functions

;; Contract management
(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (set-treasury-status (new-status (string-ascii 20)))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq new-status TREASURY_ACTIVE) 
                  (or (is-eq new-status TREASURY_LOCKED) 
                      (is-eq new-status TREASURY_EMERGENCY))) ERR_INVALID_STATUS)
    (var-set treasury-status new-status)
    (ok true)
  )
)

(define-public (set-tax-reporter-contract (contract-address principal))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (var-set tax-reporter-contract (some contract-address))
    (ok true)
  )
)

(define-public (authorize-contract 
  (contract-address principal)
  (contract-name (string-ascii 50))
  (permissions (list 10 (string-ascii 20))))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (map-set authorized-contracts
      { contract-address: contract-address }
      {
        contract-name: contract-name,
        permissions: permissions,
        authorized-by: tx-sender,
        authorized-at: stacks-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Company treasury management
(define-public (setup-company-treasury
  (company-id principal)
  (withdrawal-limit uint)
  (authorized-signers (list 5 principal))
  (requires-multi-sig bool))
  (begin
    (asserts! (is-authorized-caller company-id) ERR_UNAUTHORIZED)
    (map-set company-treasury-settings
      { company-id: company-id }
      {
        auto-pay-enabled: false,
        withdrawal-limit: withdrawal-limit,
        withdrawal-period: u2016, ;; Approximately 2 weeks in blocks
        last-withdrawal: u0,
        authorized-signers: authorized-signers,
        requires-multi-sig: requires-multi-sig,
        notification-threshold: (/ withdrawal-limit u10) ;; 10% of limit
      }
    )
    (ok true)
  )
)

;; Deposit funds to company treasury
(define-public (deposit-funds (company-id principal) (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-eq (var-get treasury-status) TREASURY_ACTIVE) ERR_TREASURY_LOCKED)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update company balance
    (update-company-balance company-id (to-int amount) false)
    
    ;; Create payment record
    (let ((payment-id (generate-payment-id)))
      (map-set payments
        { payment-id: payment-id }
        {
          from: tx-sender,
          to: company-id,
          amount: amount,
          purpose: "Treasury Deposit",
          status: PAYMENT_COMPLETED,
          created-at: stacks-block-height,
          completed-at: (some stacks-block-height),
          reference-id: none,
          metadata: ""
        }
      )
      (ok payment-id)
    )
  )
)

;; Withdraw funds from company treasury
(define-public (withdraw-funds (company-id principal) (amount uint) (purpose (string-ascii 100)))
  (let 
    (
      (current-balance (get available-balance (unwrap! (map-get? company-balances { company-id: company-id }) ERR_INSUFFICIENT_FUNDS)))
      (treasury-settings (map-get? company-treasury-settings { company-id: company-id }))
    )
    (asserts! (is-authorized-caller company-id) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= current-balance amount) ERR_INSUFFICIENT_FUNDS)
    (asserts! (is-eq (var-get treasury-status) TREASURY_ACTIVE) ERR_TREASURY_LOCKED)
    
    ;; Check withdrawal limits if settings exist
    (match treasury-settings
      settings (begin
        (asserts! (<= amount (get withdrawal-limit settings)) ERR_INVALID_AMOUNT)
        (asserts! (>= stacks-block-height (+ (get last-withdrawal settings) (get withdrawal-period settings))) ERR_INVALID_PERIOD)
      )
      true ;; No settings = no limits for now
    )
    
    ;; Transfer STX from contract to sender
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    ;; Update company balance
    (update-company-balance company-id (to-int (- amount)) true)
    
    ;; Update last withdrawal time
    (match treasury-settings
      settings (map-set company-treasury-settings
        { company-id: company-id }
        (merge settings { last-withdrawal: stacks-block-height })
      )
      true
    )
    
    ;; Create payment record
    (let ((payment-id (generate-payment-id)))
      (map-set payments
        { payment-id: payment-id }
        {
          from: company-id,
          to: tx-sender,
          amount: amount,
          purpose: purpose,
          status: PAYMENT_COMPLETED,
          created-at: stacks-block-height,
          completed-at: (some stacks-block-height),
          reference-id: none,
          metadata: ""
        }
      )
      (ok payment-id)
    )
  )
)

;; Create escrow account
(define-public (create-escrow
  (beneficiary principal)
  (amount uint)
  (purpose (string-ascii 100))
  (expires-in-blocks uint)
  (release-conditions (string-ascii 500)))
  (let 
    (
      (escrow-id (generate-escrow-id))
      (company-balance (get available-balance (unwrap! (map-get? company-balances { company-id: tx-sender }) ERR_INSUFFICIENT_FUNDS)))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= company-balance amount) ERR_INSUFFICIENT_FUNDS)
    (asserts! (> expires-in-blocks u0) ERR_INVALID_PERIOD)
    
    ;; Reserve funds in company balance
    (let ((current-balance (unwrap! (map-get? company-balances { company-id: tx-sender }) ERR_INSUFFICIENT_FUNDS)))
      (map-set company-balances
        { company-id: tx-sender }
        (merge current-balance {
          available-balance: (- (get available-balance current-balance) amount),
          reserved-balance: (+ (get reserved-balance current-balance) amount)
        })
      )
    )
    
    ;; Create escrow record
    (map-set escrow-accounts
      { escrow-id: escrow-id }
      {
        depositor: tx-sender,
        beneficiary: beneficiary,
        amount: amount,
        purpose: purpose,
        status: ESCROW_ACTIVE,
        created-at: stacks-block-height,
        expires-at: (+ stacks-block-height expires-in-blocks),
        release-conditions: release-conditions,
        released-at: none,
        arbiter: none
      }
    )
    
    (ok escrow-id)
  )
)

;; Release escrow funds
(define-public (release-escrow (escrow-id uint))
  (match (map-get? escrow-accounts { escrow-id: escrow-id })
    escrow-data (begin
      (asserts! (or (is-eq tx-sender (get depositor escrow-data))
                    (is-eq tx-sender (get beneficiary escrow-data))
                    (is-contract-owner)) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status escrow-data) ESCROW_ACTIVE) ERR_ESCROW_ALREADY_RELEASED)
      
      ;; Transfer funds to beneficiary
      (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (get beneficiary escrow-data))))
      
      ;; Update escrow status
      (map-set escrow-accounts
        { escrow-id: escrow-id }
        (merge escrow-data {
          status: ESCROW_RELEASED,
          released-at: (some stacks-block-height)
        })
      )
      
      ;; Update depositor's balance (remove from reserved)
      (let ((depositor-balance (unwrap! (map-get? company-balances { company-id: (get depositor escrow-data) }) ERR_INSUFFICIENT_FUNDS)))
        (map-set company-balances
          { company-id: (get depositor escrow-data) }
          (merge depositor-balance {
            reserved-balance: (- (get reserved-balance depositor-balance) (get amount escrow-data))
          })
        )
      )
      
      (ok true)
    )
    ERR_ESCROW_NOT_FOUND
  )
)

;; Set fee schedule for operations
(define-public (set-fee-schedule
  (operation-type (string-ascii 30))
  (base-fee uint)
  (percentage-fee uint)
  (minimum-fee uint)
  (maximum-fee uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (<= percentage-fee u10000) ERR_INVALID_AMOUNT) ;; Max 100%
    (asserts! (<= minimum-fee maximum-fee) ERR_INVALID_AMOUNT)
    
    (map-set fee-schedules
      { operation-type: operation-type }
      {
        base-fee: base-fee,
        percentage-fee: percentage-fee,
        minimum-fee: minimum-fee,
        maximum-fee: maximum-fee,
        last-updated: stacks-block-height,
        updated-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Process payment for tax services
(define-public (process-tax-payment
  (company-id principal)
  (service-provider principal)
  (amount uint)
  (tax-document-id uint)
  (service-type (string-ascii 30)))
  (let 
    (
      (payment-id (generate-payment-id))
      (fee (calculate-fee service-type amount))
      (total-amount (+ amount fee))
      (company-balance (get available-balance (unwrap! (map-get? company-balances { company-id: company-id }) ERR_INSUFFICIENT_FUNDS)))
    )
    (asserts! (is-authorized-caller company-id) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= company-balance total-amount) ERR_INSUFFICIENT_FUNDS)
    
    ;; Transfer payment to service provider
    (try! (as-contract (stx-transfer? amount tx-sender service-provider)))
    
    ;; Transfer fee to treasury reserve
    (if (> fee u0)
      (var-set treasury-reserve (+ (var-get treasury-reserve) fee))
      true
    )
    
    ;; Update company balance
    (update-company-balance company-id (to-int (- total-amount)) true)
    
    ;; Create payment record
    (map-set payments
      { payment-id: payment-id }
      {
        from: company-id,
        to: service-provider,
        amount: total-amount,
        purpose: service-type,
        status: PAYMENT_COMPLETED,
        created-at: stacks-block-height,
        completed-at: (some stacks-block-height),
        reference-id: (some tax-document-id),
        metadata: ""
      }
    )
    
    (ok payment-id)
  )
)

;; Emergency functions
(define-public (emergency-pause)
  (begin
    (asserts! (or (is-contract-owner) (is-eq tx-sender (var-get emergency-contact))) ERR_UNAUTHORIZED)
    (var-set treasury-status TREASURY_EMERGENCY)
    (ok true)
  )
)

(define-public (emergency-withdraw (recipient principal) (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (is-eq (var-get treasury-status) TREASURY_EMERGENCY) ERR_UNAUTHORIZED)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (ok true)
  )
)