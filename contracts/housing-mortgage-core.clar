;; Housing Micro-Mortgage Platform
;; A decentralized system for tokenized property ownership and micro-mortgage financing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-mortgage-active (err u106))
(define-constant err-property-mortgaged (err u107))
(define-constant err-payment-too-low (err u108))
(define-constant err-not-defaulted (err u109))
(define-constant err-already-paid (err u110))
(define-constant err-invalid-rate (err u111))
(define-constant err-invalid-duration (err u112))

;; Data variables
(define-data-var property-nonce uint u0)
(define-data-var mortgage-nonce uint u0)
(define-data-var payment-nonce uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points

;; Data maps
(define-map properties
  { property-id: uint }
  {
    owner: principal,
    address-hash: (string-ascii 64),
    valuation: uint,
    property-tokens: uint,
    is-mortgaged: bool,
    active-mortgage-id: (optional uint),
    registration-block: uint
  }
)

(define-map mortgages
  { mortgage-id: uint }
  {
    property-id: uint,
    borrower: principal,
    lender: principal,
    principal-amount: uint,
    interest-rate: uint, ;; annual rate in basis points
    duration-months: uint,
    monthly-payment: uint,
    total-paid: uint,
    remaining-balance: uint,
    start-block: uint,
    last-payment-block: uint,
    payments-made: uint,
    is-active: bool,
    is-defaulted: bool
  }
)

(define-map payment-history
  { payment-id: uint }
  {
    mortgage-id: uint,
    payer: principal,
    amount: uint,
    payment-block: uint,
    payment-number: uint,
    principal-portion: uint,
    interest-portion: uint
  }
)

(define-map user-balances
  { user: principal }
  { stx-balance: uint }
)

(define-map property-ownership-tokens
  { owner: principal, property-id: uint }
  { token-amount: uint }
)

;; Read-only functions

(define-read-only (get-property-info (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-mortgage-details (mortgage-id uint))
  (map-get? mortgages { mortgage-id: mortgage-id })
)

(define-read-only (get-payment-record (payment-id uint))
  (map-get? payment-history { payment-id: payment-id })
)

(define-read-only (get-user-balance (user principal))
  (default-to { stx-balance: u0 } (map-get? user-balances { user: user }))
)

(define-read-only (get-token-balance (owner principal) (property-id uint))
  (default-to { token-amount: u0 } 
    (map-get? property-ownership-tokens { owner: owner, property-id: property-id }))
)

(define-read-only (calculate-monthly-payment (principal-amount uint) (annual-rate uint) (months uint))
  (let
    (
      (monthly-rate (/ annual-rate u1200)) ;; convert annual basis points to monthly decimal
      (numerator (* principal-amount monthly-rate))
      (denominator (- u100000 (/ u100000 (pow (+ u100 monthly-rate) months))))
    )
    (if (is-eq monthly-rate u0)
      (/ principal-amount months)
      (/ (* numerator u100) denominator)
    )
  )
)

(define-read-only (check-mortgage-status (mortgage-id uint))
  (match (map-get? mortgages { mortgage-id: mortgage-id })
    mortgage-data
      (ok {
        is-active: (get is-active mortgage-data),
        is-defaulted: (get is-defaulted mortgage-data),
        payments-made: (get payments-made mortgage-data),
        remaining-balance: (get remaining-balance mortgage-data)
      })
    err-not-found
  )
)

(define-read-only (get-platform-fee-rate)
  (ok (var-get platform-fee-rate))
)

;; Public functions

(define-public (register-property (address-hash (string-ascii 64)) (valuation uint) (token-supply uint))
  (let
    (
      (property-id (+ (var-get property-nonce) u1))
    )
    (asserts! (> valuation u0) err-invalid-amount)
    (asserts! (> token-supply u0) err-invalid-amount)
    
    (map-set properties
      { property-id: property-id }
      {
        owner: tx-sender,
        address-hash: address-hash,
        valuation: valuation,
        property-tokens: token-supply,
        is-mortgaged: false,
        active-mortgage-id: none,
        registration-block: stacks-block-height
      }
    )
    
    (map-set property-ownership-tokens
      { owner: tx-sender, property-id: property-id }
      { token-amount: token-supply }
    )
    
    (var-set property-nonce property-id)
    (ok property-id)
  )
)

(define-public (create-mortgage 
  (property-id uint) 
  (lender principal) 
  (principal-amount uint) 
  (annual-interest-rate uint) 
  (duration-months uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (mortgage-id (+ (var-get mortgage-nonce) u1))
      (monthly-payment (calculate-monthly-payment principal-amount annual-interest-rate duration-months))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (not (get is-mortgaged property)) err-property-mortgaged)
    (asserts! (> principal-amount u0) err-invalid-amount)
    (asserts! (<= annual-interest-rate u10000) err-invalid-rate) ;; max 100% annual
    (asserts! (and (>= duration-months u12) (<= duration-months u360)) err-invalid-duration)
    (asserts! (<= principal-amount (get valuation property)) err-invalid-amount)
    
    (map-set mortgages
      { mortgage-id: mortgage-id }
      {
        property-id: property-id,
        borrower: tx-sender,
        lender: lender,
        principal-amount: principal-amount,
        interest-rate: annual-interest-rate,
        duration-months: duration-months,
        monthly-payment: monthly-payment,
        total-paid: u0,
        remaining-balance: principal-amount,
        start-block: stacks-block-height,
        last-payment-block: stacks-block-height,
        payments-made: u0,
        is-active: true,
        is-defaulted: false
      }
    )
    
    (map-set properties
      { property-id: property-id }
      (merge property { 
        is-mortgaged: true, 
        active-mortgage-id: (some mortgage-id) 
      })
    )
    
    (var-set mortgage-nonce mortgage-id)
    (ok mortgage-id)
  )
)

(define-public (make-payment (mortgage-id uint) (payment-amount uint))
  (let
    (
      (mortgage (unwrap! (map-get? mortgages { mortgage-id: mortgage-id }) err-not-found))
      (payment-id (+ (var-get payment-nonce) u1))
      (interest-portion (/ (* (get remaining-balance mortgage) (get interest-rate mortgage)) u120000))
      (principal-portion (- payment-amount interest-portion))
      (new-balance (if (> (get remaining-balance mortgage) principal-portion)
                     (- (get remaining-balance mortgage) principal-portion)
                     u0))
      (new-payments-made (+ (get payments-made mortgage) u1))
    )
    (asserts! (get is-active mortgage) err-not-found)
    (asserts! (is-eq (get borrower mortgage) tx-sender) err-unauthorized)
    (asserts! (>= payment-amount (get monthly-payment mortgage)) err-payment-too-low)
    
    (map-set payment-history
      { payment-id: payment-id }
      {
        mortgage-id: mortgage-id,
        payer: tx-sender,
        amount: payment-amount,
        payment-block: stacks-block-height,
        payment-number: new-payments-made,
        principal-portion: principal-portion,
        interest-portion: interest-portion
      }
    )
    
    (if (is-eq new-balance u0)
      (begin
        (map-set mortgages
          { mortgage-id: mortgage-id }
          (merge mortgage {
            total-paid: (+ (get total-paid mortgage) payment-amount),
            remaining-balance: u0,
            last-payment-block: stacks-block-height,
            payments-made: new-payments-made,
            is-active: false
          })
        )
        (let
          (
            (property (unwrap! (map-get? properties { property-id: (get property-id mortgage) }) err-not-found))
          )
          (map-set properties
            { property-id: (get property-id mortgage) }
            (merge property { 
              is-mortgaged: false, 
              active-mortgage-id: none 
            })
          )
          (ok { paid-off: true, remaining: u0 })
        )
      )
      (begin
        (map-set mortgages
          { mortgage-id: mortgage-id }
          (merge mortgage {
            total-paid: (+ (get total-paid mortgage) payment-amount),
            remaining-balance: new-balance,
            last-payment-block: stacks-block-height,
            payments-made: new-payments-made
          })
        )
        (var-set payment-nonce payment-id)
        (ok { paid-off: false, remaining: new-balance })
      )
    )
  )
)

(define-public (mark-default (mortgage-id uint))
  (let
    (
      (mortgage (unwrap! (map-get? mortgages { mortgage-id: mortgage-id }) err-not-found))
      (blocks-since-payment (- stacks-block-height (get last-payment-block mortgage)))
      (missed-payments (/ blocks-since-payment u4320)) ;; ~30 days in blocks
    )
    (asserts! (get is-active mortgage) err-not-found)
    (asserts! (>= missed-payments u2) err-not-defaulted)
    
    (map-set mortgages
      { mortgage-id: mortgage-id }
      (merge mortgage { is-defaulted: true })
    )
    
    (ok true)
  )
)

(define-public (liquidate-collateral (mortgage-id uint))
  (let
    (
      (mortgage (unwrap! (map-get? mortgages { mortgage-id: mortgage-id }) err-not-found))
      (property (unwrap! (map-get? properties { property-id: (get property-id mortgage) }) err-not-found))
    )
    (asserts! (get is-defaulted mortgage) err-not-defaulted)
    (asserts! (or (is-eq tx-sender (get lender mortgage)) (is-eq tx-sender contract-owner)) err-unauthorized)
    
    (map-set properties
      { property-id: (get property-id mortgage) }
      (merge property { 
        owner: (get lender mortgage),
        is-mortgaged: false,
        active-mortgage-id: none
      })
    )
    
    (map-set mortgages
      { mortgage-id: mortgage-id }
      (merge mortgage { is-active: false })
    )
    
    (ok true)
  )
)

(define-public (update-platform-fee (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u1000) err-invalid-rate) ;; max 10%
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

;; title: housing-mortgage-core
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

