;; title: YieldInvoice
;; version: 1.0.0
;; summary: An invoice protocol where escrowed payments earn yield while awaiting settlement
;; description: This contract allows users to create invoices, escrow payments that earn yield,
;;              and distribute rewards to both payer and payee upon settlement.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-paid (err u103))
(define-constant err-already-settled (err u104))
(define-constant err-insufficient-amount (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-invalid-recipient (err u107))

;; Invoice status constants
(define-constant status-pending u0)
(define-constant status-paid u1)
(define-constant status-settled u2)
(define-constant status-cancelled u3)

;; Yield distribution percentages (basis points: 10000 = 100%)
(define-constant payer-yield-share u3000)  ;; 30% to payer
(define-constant payee-yield-share u7000)  ;; 70% to payee

;; data vars
;;
(define-data-var invoice-nonce uint u0)
(define-data-var total-yield-earned uint u0)
(define-data-var protocol-fee-percentage uint u100) ;; 1% fee (in basis points)

;; data maps
;;
(define-map invoices
  { invoice-id: uint }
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
)

(define-map yield-balances
  { invoice-id: uint }
  {
    total-yield: uint,
    payer-yield: uint,
    payee-yield: uint,
    last-updated: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    invoices-created: uint,
    invoices-paid: uint,
    total-earned: uint,
    total-yield-earned: uint
  }
)

;; public functions
;;

;; Create a new invoice
(define-public (create-invoice (amount uint) (description (string-ascii 256)))
  (let
    (
      (invoice-id (+ (var-get invoice-nonce) u1))
    )
    (asserts! (> amount u0) err-insufficient-amount)

    ;; Create the invoice
    (map-set invoices
      { invoice-id: invoice-id }
      {
        payee: tx-sender,
        payer: none,
        amount: amount,
        status: status-pending,
        created-at: stacks-block-height,
        paid-at: none,
        settled-at: none,
        description: description,
        escrowed-amount: u0,
        initial-yield: u0
      }
    )

    ;; Initialize yield tracking
    (map-set yield-balances
      { invoice-id: invoice-id }
      {
        total-yield: u0,
        payer-yield: u0,
        payee-yield: u0,
        last-updated: stacks-block-height
      }
    )

    ;; Update user stats
    (update-user-stat-simple tx-sender "created")

    ;; Increment nonce
    (var-set invoice-nonce invoice-id)

    (ok invoice-id)
  )
)

;; Pay an invoice and escrow the funds
(define-public (pay-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (amount (get amount invoice))
    )
    (asserts! (is-eq (get status invoice) status-pending) err-invalid-status)
    (asserts! (> amount u0) err-insufficient-amount)

    ;; Transfer STX to contract (escrow)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update invoice
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        payer: (some tx-sender),
        status: status-paid,
        paid-at: (some stacks-block-height),
        escrowed-amount: amount,
        initial-yield: u0
      })
    )

    ;; Update yield tracking timestamp
    (map-set yield-balances
      { invoice-id: invoice-id }
      (merge (unwrap! (map-get? yield-balances { invoice-id: invoice-id }) err-not-found)
        { last-updated: stacks-block-height }
      )
    )

    ;; Update user stats
    (update-user-stat-simple tx-sender "paid")

    (ok true)
  )
)

;; Simulate yield accrual (in a real implementation, this would integrate with a yield protocol)
(define-public (accrue-yield (invoice-id uint) (yield-amount uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (yield-data (unwrap! (map-get? yield-balances { invoice-id: invoice-id }) err-not-found))
      (payer-share (/ (* yield-amount payer-yield-share) u10000))
      (payee-share (/ (* yield-amount payee-yield-share) u10000))
    )
    (asserts! (is-eq (get status invoice) status-paid) err-invalid-status)

    ;; Update yield balances
    (map-set yield-balances
      { invoice-id: invoice-id }
      {
        total-yield: (+ (get total-yield yield-data) yield-amount),
        payer-yield: (+ (get payer-yield yield-data) payer-share),
        payee-yield: (+ (get payee-yield yield-data) payee-share),
        last-updated: stacks-block-height
      }
    )

    ;; Update total yield earned
    (var-set total-yield-earned (+ (var-get total-yield-earned) yield-amount))

    (ok true)
  )
)

;; Settle an invoice and distribute funds + yield
(define-public (settle-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (yield-data (unwrap! (map-get? yield-balances { invoice-id: invoice-id }) err-not-found))
      (payee (get payee invoice))
      (payer (unwrap! (get payer invoice) err-not-found))
      (escrowed-amount (get escrowed-amount invoice))
      (protocol-fee (/ (* escrowed-amount (var-get protocol-fee-percentage)) u10000))
      (payee-principal-amount (- escrowed-amount protocol-fee))
      (payee-yield (get payee-yield yield-data))
      (payer-yield (get payer-yield yield-data))
      (total-payee-amount (+ payee-principal-amount payee-yield))
    )
    ;; Only payee can settle
    (asserts! (is-eq tx-sender payee) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-paid) err-invalid-status)

    ;; Transfer principal amount (minus fee) + yield to payee
    (try! (as-contract (stx-transfer? total-payee-amount tx-sender payee)))

    ;; Transfer yield back to payer
    (if (> payer-yield u0)
      (try! (as-contract (stx-transfer? payer-yield tx-sender payer)))
      true
    )

    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        status: status-settled,
        settled-at: (some stacks-block-height)
      })
    )

    ;; Update user stats
    (update-user-stat payee "earned" total-payee-amount payee-yield)
    (update-user-stat payer "yield-earned" u0 payer-yield)

    (ok true)
  )
)

;; Cancel an unpaid invoice
(define-public (cancel-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )
    ;; Only payee can cancel
    (asserts! (is-eq tx-sender (get payee invoice)) err-unauthorized)
    (asserts! (is-eq (get status invoice) status-pending) err-invalid-status)

    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice { status: status-cancelled })
    )

    (ok true)
  )
)

;; Update protocol fee (owner only)
(define-public (set-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-insufficient-amount) ;; Max 10% fee
    (var-set protocol-fee-percentage new-fee)
    (ok true)
  )
)

;; read only functions
;;

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
  (ok (map-get? invoices { invoice-id: invoice-id }))
)

;; Get yield details for an invoice
(define-read-only (get-yield-balance (invoice-id uint))
  (ok (map-get? yield-balances { invoice-id: invoice-id }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats { user: user }))
)

;; Get current invoice nonce
(define-read-only (get-invoice-nonce)
  (ok (var-get invoice-nonce))
)

;; Get total yield earned across all invoices
(define-read-only (get-total-yield-earned)
  (ok (var-get total-yield-earned))
)

;; Get protocol fee percentage
(define-read-only (get-protocol-fee)
  (ok (var-get protocol-fee-percentage))
)

;; Check if user is payee of an invoice
(define-read-only (is-payee (invoice-id uint) (user principal))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice (ok (is-eq (get payee invoice) user))
    (ok false)
  )
)

;; Check if user is payer of an invoice
(define-read-only (is-payer (invoice-id uint) (user principal))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice (match (get payer invoice)
      payer-principal (ok (is-eq payer-principal user))
      (ok false)
    )
    (ok false)
  )
)

;; private functions
;;

;; Update user statistics
(define-private (update-user-stat (user principal) (stat-type (string-ascii 20)) (earned uint) (yield uint))
  (let
    (
      (current-stats (default-to
        { invoices-created: u0, invoices-paid: u0, total-earned: u0, total-yield-earned: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (if (is-eq stat-type "created")
        (merge current-stats { invoices-created: (+ (get invoices-created current-stats) u1) })
        (if (is-eq stat-type "paid")
          (merge current-stats { invoices-paid: (+ (get invoices-paid current-stats) u1) })
          (if (is-eq stat-type "earned")
            (merge current-stats {
              total-earned: (+ (get total-earned current-stats) earned),
              total-yield-earned: (+ (get total-yield-earned current-stats) yield)
            })
            (merge current-stats {
              total-yield-earned: (+ (get total-yield-earned current-stats) yield)
            })
          )
        )
      )
    )
    true
  )
)

;; Simplified update function for cases without earned/yield amounts
(define-private (update-user-stat-simple (user principal) (stat-type (string-ascii 20)))
  (update-user-stat user stat-type u0 u0)
)
