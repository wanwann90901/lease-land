;; LeaseLand - Decentralized Land Lease Marketplace
;; A transparent, trustless platform for land lease agreements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-lease-not-active (err u106))
(define-constant err-lease-active (err u107))
(define-constant err-payment-failed (err u108))
(define-constant err-already-paid (err u109))
(define-constant err-property-unavailable (err u110))
(define-constant err-invalid-status (err u111))

;; Property status enumeration
(define-constant status-available u1)
(define-constant status-leased u2)
(define-constant status-maintenance u3)
(define-constant status-delisted u4)

;; Lease status enumeration
(define-constant lease-status-pending u1)
(define-constant lease-status-active u2)
(define-constant lease-status-completed u3)
(define-constant lease-status-terminated u4)

;; Data Variables
(define-data-var property-nonce uint u0)
(define-data-var lease-nonce uint u0)
(define-data-var platform-fee-percent uint u2)
(define-data-var total-properties-listed uint u0)
(define-data-var total-active-leases uint u0)
(define-data-var total-completed-leases uint u0)

;; Data Maps
;; Property registry
(define-map properties
  { property-id: uint }
  {
    owner: principal,
    location-hash: (buff 32),
    size-sqm: uint,
    price-per-period: uint,
    min-lease-periods: uint,
    max-lease-periods: uint,
    deposit-amount: uint,
    status: uint,
    created-at: uint,
    total-leases: uint
  }
)

;; Lease agreements
(define-map leases
  { lease-id: uint }
  {
    property-id: uint,
    landlord: principal,
    tenant: principal,
    start-block: uint,
    end-block: uint,
    period-length: uint,
    total-periods: uint,
    price-per-period: uint,
    deposit-paid: uint,
    periods-paid: uint,
    status: uint,
    last-payment-block: uint
  }
)

;; Payment records
(define-map payment-history
  { lease-id: uint, period: uint }
  {
    amount: uint,
    paid-at: uint,
    paid-by: principal
  }
)

;; Escrow balances
(define-map escrow-balances
  { lease-id: uint }
  { amount: uint }
)

;; User ratings
(define-map user-ratings
  { user: principal }
  {
    total-rating: uint,
    rating-count: uint,
    leases-completed: uint
  }
)

;; Property to active lease mapping
(define-map property-active-lease
  { property-id: uint }
  { lease-id: uint }
)

;; User property count
(define-map user-property-count
  { user: principal }
  { count: uint }
)

;; Read-only functions

(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-payment-record (lease-id uint) (period uint))
  (map-get? payment-history { lease-id: lease-id, period: period })
)

(define-read-only (get-escrow-balance (lease-id uint))
  (default-to { amount: u0 }
    (map-get? escrow-balances { lease-id: lease-id }))
)

(define-read-only (get-user-rating (user principal))
  (default-to { total-rating: u0, rating-count: u0, leases-completed: u0 }
    (map-get? user-ratings { user: user }))
)

(define-read-only (get-platform-fee-percent)
  (var-get platform-fee-percent)
)

(define-read-only (get-property-count)
  (var-get property-nonce)
)

(define-read-only (get-lease-count)
  (var-get lease-nonce)
)

(define-read-only (get-total-properties-listed)
  (var-get total-properties-listed)
)

(define-read-only (get-total-active-leases)
  (var-get total-active-leases)
)

(define-read-only (get-total-completed-leases)
  (var-get total-completed-leases)
)

(define-read-only (get-property-active-lease (property-id uint))
  (map-get? property-active-lease { property-id: property-id })
)

(define-read-only (calculate-total-lease-cost (price-per-period uint) (periods uint))
  (* price-per-period periods)
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u100)
)

(define-read-only (is-property-available (property-id uint))
  (match (map-get? properties { property-id: property-id })
    property (is-eq (get status property) status-available)
    false)
)

(define-read-only (is-lease-active (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease (is-eq (get status lease) lease-status-active)
    false)
)

;; Public functions

;; List a new property
(define-public (list-property
  (location-hash (buff 32))
  (size-sqm uint)
  (price-per-period uint)
  (min-lease-periods uint)
  (max-lease-periods uint)
  (deposit-amount uint))
  (let
    (
      (property-id (+ (var-get property-nonce) u1))
    )
    (asserts! (> size-sqm u0) err-invalid-params)
    (asserts! (> price-per-period u0) err-invalid-params)
    (asserts! (> min-lease-periods u0) err-invalid-params)
    (asserts! (<= min-lease-periods max-lease-periods) err-invalid-params)
    (asserts! (> deposit-amount u0) err-invalid-params)
    
    (map-set properties
      { property-id: property-id }
      {
        owner: tx-sender,
        location-hash: location-hash,
        size-sqm: size-sqm,
        price-per-period: price-per-period,
        min-lease-periods: min-lease-periods,
        max-lease-periods: max-lease-periods,
        deposit-amount: deposit-amount,
        status: status-available,
        created-at: stacks-block-height,
        total-leases: u0
      }
    )
    
    (var-set property-nonce property-id)
    (var-set total-properties-listed (+ (var-get total-properties-listed) u1))
    
    ;; Update user property count
    (map-set user-property-count
      { user: tx-sender }
      { count: (+ (default-to u0 (get count (map-get? user-property-count { user: tx-sender }))) u1) }
    )
    
    (ok property-id)
  )
)

;; Update property details
(define-public (update-property
  (property-id uint)
  (price-per-period uint)
  (min-lease-periods uint)
  (max-lease-periods uint)
  (deposit-amount uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status property) status-available) err-lease-active)
    (asserts! (> price-per-period u0) err-invalid-params)
    (asserts! (> min-lease-periods u0) err-invalid-params)
    (asserts! (<= min-lease-periods max-lease-periods) err-invalid-params)
    
    (map-set properties
      { property-id: property-id }
      (merge property {
        price-per-period: price-per-period,
        min-lease-periods: min-lease-periods,
        max-lease-periods: max-lease-periods,
        deposit-amount: deposit-amount
      })
    )
    (ok true)
  )
)

;; Change property status
(define-public (update-property-status (property-id uint) (new-status uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
    )
    (asserts! (is-eq (get owner property) tx-sender) err-unauthorized)
    (asserts! (or (is-eq new-status status-available)
                  (is-eq new-status status-maintenance)
                  (is-eq new-status status-delisted)) err-invalid-params)
    
    (map-set properties
      { property-id: property-id }
      (merge property { status: new-status })
    )
    (ok true)
  )
)

;; Create a lease request
(define-public (create-lease (property-id uint) (periods uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (lease-id (+ (var-get lease-nonce) u1))
      (deposit (get deposit-amount property))
      (price (get price-per-period property))
      (total-cost (+ deposit (* price periods)))
      (period-length u144) ;; approximately 1 day in blocks
    )
    (asserts! (is-eq (get status property) status-available) err-property-unavailable)
    (asserts! (>= periods (get min-lease-periods property)) err-invalid-params)
    (asserts! (<= periods (get max-lease-periods property)) err-invalid-params)
    (asserts! (not (is-eq tx-sender (get owner property))) err-unauthorized)
    
    ;; Transfer deposit to escrow
    (try! (stx-transfer? deposit tx-sender (as-contract tx-sender)))
    
    ;; Create lease record
    (map-set leases
      { lease-id: lease-id }
      {
        property-id: property-id,
        landlord: (get owner property),
        tenant: tx-sender,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height (* period-length periods)),
        period-length: period-length,
        total-periods: periods,
        price-per-period: price,
        deposit-paid: deposit,
        periods-paid: u0,
        status: lease-status-active,
        last-payment-block: stacks-block-height
      }
    )
    
    ;; Store escrow
    (map-set escrow-balances
      { lease-id: lease-id }
      { amount: deposit }
    )
    
    ;; Update property status
    (map-set properties
      { property-id: property-id }
      (merge property {
        status: status-leased,
        total-leases: (+ (get total-leases property) u1)
      })
    )
    
    ;; Link property to lease
    (map-set property-active-lease
      { property-id: property-id }
      { lease-id: lease-id }
    )
    
    (var-set lease-nonce lease-id)
    (var-set total-active-leases (+ (var-get total-active-leases) u1))
    
    (ok lease-id)
  )
)

;; Make a lease payment
(define-public (make-payment (lease-id uint) (period uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (payment-amount (get price-per-period lease))
      (platform-fee (calculate-platform-fee payment-amount))
      (landlord-amount (- payment-amount platform-fee))
    )
    (asserts! (is-eq (get tenant lease) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status lease) lease-status-active) err-lease-not-active)
    (asserts! (<= period (get total-periods lease)) err-invalid-params)
    (asserts! (is-none (map-get? payment-history { lease-id: lease-id, period: period })) err-already-paid)
    
    ;; Transfer payment to landlord
    (try! (stx-transfer? landlord-amount tx-sender (get landlord lease)))
    
    ;; Transfer platform fee to contract owner
    (try! (stx-transfer? platform-fee tx-sender contract-owner))
    
    ;; Record payment
    (map-set payment-history
      { lease-id: lease-id, period: period }
      {
        amount: payment-amount,
        paid-at: stacks-block-height,
        paid-by: tx-sender
      }
    )
    
    ;; Update lease
    (map-set leases
      { lease-id: lease-id }
      (merge lease {
        periods-paid: (+ (get periods-paid lease) u1),
        last-payment-block: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Complete a lease
(define-public (complete-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances { lease-id: lease-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get landlord lease))
                  (is-eq tx-sender (get tenant lease))) err-unauthorized)
    (asserts! (is-eq (get status lease) lease-status-active) err-invalid-status)
    (asserts! (>= stacks-block-height (get end-block lease)) err-invalid-params)
    
    ;; Return deposit to tenant
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get tenant lease))))
    
    ;; Update lease status
    (map-set leases
      { lease-id: lease-id }
      (merge lease { status: lease-status-completed })
    )
    
    ;; Clear escrow
    (map-delete escrow-balances { lease-id: lease-id })
    
    ;; Update property status
    (let
      (
        (property (unwrap! (map-get? properties { property-id: (get property-id lease) }) err-not-found))
      )
      (map-set properties
        { property-id: (get property-id lease) }
        (merge property { status: status-available })
      )
    )
    
    ;; Remove active lease mapping
    (map-delete property-active-lease { property-id: (get property-id lease) })
    
    (var-set total-active-leases (- (var-get total-active-leases) u1))
    (var-set total-completed-leases (+ (var-get total-completed-leases) u1))
    
    (ok true)
  )
)

;; Terminate lease early
(define-public (terminate-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances { lease-id: lease-id }) err-not-found))
      (penalty (/ (get amount escrow) u2)) ;; 50% penalty
    )
    (asserts! (is-eq tx-sender (get tenant lease)) err-unauthorized)
    (asserts! (is-eq (get status lease) lease-status-active) err-invalid-status)
    
    ;; Transfer penalty to landlord
    (try! (as-contract (stx-transfer? penalty tx-sender (get landlord lease))))
    
    ;; Return remaining deposit to tenant
    (try! (as-contract (stx-transfer? (- (get amount escrow) penalty) tx-sender (get tenant lease))))
    
    ;; Update lease status
    (map-set leases
      { lease-id: lease-id }
      (merge lease { status: lease-status-terminated })
    )
    
    ;; Clear escrow
    (map-delete escrow-balances { lease-id: lease-id })
    
    ;; Update property status
    (let
      (
        (property (unwrap! (map-get? properties { property-id: (get property-id lease) }) err-not-found))
      )
      (map-set properties
        { property-id: (get property-id lease) }
        (merge property { status: status-available })
      )
    )
    
    ;; Remove active lease mapping
    (map-delete property-active-lease { property-id: (get property-id lease) })
    
    (var-set total-active-leases (- (var-get total-active-leases) u1))
    
    (ok true)
  )
)

;; Rate a user after lease completion
(define-public (rate-user (user principal) (rating uint))
  (let
    (
      (current-rating (get-user-rating user))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-params)
    
    (map-set user-ratings
      { user: user }
      {
        total-rating: (+ (get total-rating current-rating) rating),
        rating-count: (+ (get rating-count current-rating) u1),
        leases-completed: (get leases-completed current-rating)
      }
    )
    (ok true)
  )
)

;; Update platform fee (contract owner only)
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-params) ;; Max 10%
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)

;; title: lease-land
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

