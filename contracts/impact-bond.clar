;; NGO Impact Bonds Smart Contract
;; Enables outcome-based financing for social impact projects

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-PROJECT-ALREADY-FUNDED (err u103))
(define-constant ERR-PROJECT-NOT-ACTIVE (err u104))
(define-constant ERR-ALREADY-VERIFIED (err u105))
(define-constant ERR-NOT-VERIFIED (err u106))
(define-constant ERR-ALREADY-CLAIMED (err u107))
(define-constant ERR-NO-INVESTMENT (err u108))
(define-constant ERR-INSUFFICIENT-FUNDS (err u109))
(define-constant ERR-PROJECT-EXPIRED (err u110))
(define-constant ERR-INVALID-STATUS (err u111))
(define-constant ERR-NGO-NOT-REGISTERED (err u112))
(define-constant ERR-ALREADY-REGISTERED (err u113))
(define-constant ERR-INVALID-PARAMS (err u114))
(define-constant ERR-NOT-VERIFIER (err u115))
(define-constant ERR-TRANSFER-FAILED (err u116))

;; Project Status Constants
(define-constant STATUS-PENDING u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-FAILED u4)

;; Minimum and Maximum Values
(define-constant MIN-INVESTMENT u1000000) ;; 1 STX in microSTX
(define-constant MAX-PROJECT-DURATION u52560) ;; ~1 year in blocks
(define-constant MIN-SUCCESS-RATING u0)
(define-constant MAX-SUCCESS-RATING u100)
(define-constant BASE-RETURN-MULTIPLIER u100)

;; Data Variables
(define-data-var project-nonce uint u0)
(define-data-var investment-nonce uint u0)
(define-data-var verification-nonce uint u0)
(define-data-var metric-nonce uint u0)

;; Data Maps

;; NGO Registration
(define-map ngos
  principal
  {
    name: (string-ascii 100),
    registered-at: uint,
    total-projects: uint,
    active: bool
  }
)

;; Projects
(define-map projects
  uint
  {
    ngo: principal,
    name: (string-ascii 200),
    description: (string-utf8 500),
    funding-goal: uint,
    current-funding: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    success-threshold: uint,
    return-rate: uint,
    created-at: uint,
    verified: bool,
    verification-score: uint
  }
)

;; Investments
(define-map investments
  { project-id: uint, investor: principal }
  {
    amount: uint,
    invested-at: uint,
    claimed: bool,
    return-amount: uint
  }
)

;; Investment Tracking by ID
(define-map investment-records
  uint
  {
    project-id: uint,
    investor: principal,
    amount: uint,
    timestamp: uint
  }
)

;; Verifications
(define-map verifications
  uint
  {
    project-id: uint,
    verifier: principal,
    success-rating: uint,
    outcome-data: (string-utf8 500),
    verified-at: uint,
    approved: bool
  }
)

;; Authorized Verifiers
(define-map verifiers
  principal
  {
    authorized: bool,
    verifications-count: uint,
    authorized-at: uint
  }
)

;; Project Metrics
(define-map project-metrics
  uint
  {
    project-id: uint,
    metric-name: (string-ascii 100),
    target-value: uint,
    actual-value: uint,
    measured: bool
  }
)

;; Project Investor List
(define-map project-investors
  { project-id: uint, index: uint }
  principal
)

(define-map project-investor-count
  uint
  uint
)

;; Read-Only Functions

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-ngo (ngo-address principal))
  (map-get? ngos ngo-address)
)

(define-read-only (get-investment (project-id uint) (investor principal))
  (map-get? investments { project-id: project-id, investor: investor })
)

(define-read-only (get-verification (verification-id uint))
  (map-get? verifications verification-id)
)

(define-read-only (get-verifier (verifier-address principal))
  (map-get? verifiers verifier-address)
)

(define-read-only (get-project-metric (metric-id uint))
  (map-get? project-metrics metric-id)
)

(define-read-only (get-project-nonce)
  (ok (var-get project-nonce))
)

(define-read-only (get-investment-nonce)
  (ok (var-get investment-nonce))
)

(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

(define-read-only (is-ngo-registered (ngo-address principal))
  (match (map-get? ngos ngo-address)
    ngo-data (ok (get active ngo-data))
    (ok false)
  )
)

(define-read-only (is-authorized-verifier (verifier-address principal))
  (match (map-get? verifiers verifier-address)
    verifier-data (ok (get authorized verifier-data))
    (ok false)
  )
)

(define-read-only (calculate-return (investment-amount uint) (return-rate uint) (success-rating uint))
  (let
    (
      (base-return (/ (* investment-amount return-rate) u100))
      (adjusted-return (/ (* base-return success-rating) MAX-SUCCESS-RATING))
    )
    (ok (+ investment-amount adjusted-return))
  )
)

(define-read-only (get-project-funding-percentage (project-id uint))
  (match (map-get? projects project-id)
    project-data
      (let
        (
          (goal (get funding-goal project-data))
          (current (get current-funding project-data))
        )
        (if (> goal u0)
          (ok (/ (* current u100) goal))
          (ok u0)
        )
      )
    ERR-PROJECT-NOT-FOUND
  )
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-registered-ngo (ngo-address principal))
  (match (map-get? ngos ngo-address)
    ngo-data (get active ngo-data)
    false
  )
)

(define-private (is-verifier-authorized (verifier-address principal))
  (match (map-get? verifiers verifier-address)
    verifier-data (get authorized verifier-data)
    false
  )
)

(define-private (increment-project-nonce)
  (let
    ((current-nonce (var-get project-nonce)))
    (var-set project-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-investment-nonce)
  (let
    ((current-nonce (var-get investment-nonce)))
    (var-set investment-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-verification-nonce)
  (let
    ((current-nonce (var-get verification-nonce)))
    (var-set verification-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-metric-nonce)
  (let
    ((current-nonce (var-get metric-nonce)))
    (var-set metric-nonce (+ current-nonce u1))
    current-nonce
  )
)

;; Public Functions

;; Register NGO
(define-public (register-ngo (name (string-ascii 100)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (is-registered-ngo caller)) ERR-ALREADY-REGISTERED)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMS)
    (ok (map-set ngos caller {
      name: name,
      registered-at: stacks-block-height,
      total-projects: u0,
      active: true
    }))
  )
)

;; Authorize Verifier
(define-public (authorize-verifier (verifier-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set verifiers verifier-address {
      authorized: true,
      verifications-count: u0,
      authorized-at: stacks-block-height
    }))
  )
)

;; Create Project
(define-public (create-project
  (name (string-ascii 200))
  (description (string-utf8 500))
  (funding-goal uint)
  (duration uint)
  (success-threshold uint)
  (return-rate uint)
  )
  (let
    (
      (caller tx-sender)
      (project-id (increment-project-nonce))
      (end-height (+ stacks-block-height duration))
    )
    (asserts! (is-registered-ngo caller) ERR-NGO-NOT-REGISTERED)
    (asserts! (> funding-goal u0) ERR-INVALID-AMOUNT)
    (asserts! (> duration u0) ERR-INVALID-PARAMS)
    (asserts! (<= duration MAX-PROJECT-DURATION) ERR-INVALID-PARAMS)
    (asserts! (and (>= success-threshold MIN-SUCCESS-RATING) (<= success-threshold MAX-SUCCESS-RATING)) ERR-INVALID-PARAMS)
    (asserts! (> (len name) u0) ERR-INVALID-PARAMS)
    
    (map-set projects project-id {
      ngo: caller,
      name: name,
      description: description,
      funding-goal: funding-goal,
      current-funding: u0,
      start-block: stacks-block-height,
      end-block: end-height,
      status: STATUS-PENDING,
      success-threshold: success-threshold,
      return-rate: return-rate,
      created-at: stacks-block-height,
      verified: false,
      verification-score: u0
    })
    
    (map-set project-investor-count project-id u0)
    
    (match (map-get? ngos caller)
      ngo-data
        (map-set ngos caller (merge ngo-data { total-projects: (+ (get total-projects ngo-data) u1) }))
      false
    )
    
    (ok project-id)
  )
)

;; Invest in Project
(define-public (invest (project-id uint) (amount uint))
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (existing-investment (map-get? investments { project-id: project-id, investor: caller }))
      (current-amount (match existing-investment inv (get amount inv) u0))
      (new-total-amount (+ current-amount amount))
      (new-project-funding (+ (get current-funding project) amount))
      (investment-id (increment-investment-nonce))
      (investor-count (default-to u0 (map-get? project-investor-count project-id)))
    )
    (asserts! (>= amount MIN-INVESTMENT) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get status project) STATUS-PENDING) ERR-INVALID-STATUS)
    (asserts! (<= stacks-block-height (get end-block project)) ERR-PROJECT-EXPIRED)
    (asserts! (<= new-project-funding (get funding-goal project)) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (map-set investments { project-id: project-id, investor: caller } {
      amount: new-total-amount,
      invested-at: stacks-block-height,
      claimed: false,
      return-amount: u0
    })
    
    (map-set investment-records investment-id {
      project-id: project-id,
      investor: caller,
      amount: amount,
      timestamp: stacks-block-height
    })
    
    (if (is-none existing-investment)
      (begin
        (map-set project-investors { project-id: project-id, index: investor-count } caller)
        (map-set project-investor-count project-id (+ investor-count u1))
      )
      true
    )
    
    (map-set projects project-id (merge project {
      current-funding: new-project-funding,
      status: (if (>= new-project-funding (get funding-goal project)) STATUS-ACTIVE STATUS-PENDING)
    }))
    
    (ok investment-id)
  )
)

;; Add Project Metric
(define-public (add-project-metric
  (project-id uint)
  (metric-name (string-ascii 100))
  (target-value uint)
  )
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (metric-id (increment-metric-nonce))
    )
    (asserts! (is-eq caller (get ngo project)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len metric-name) u0) ERR-INVALID-PARAMS)
    (asserts! (> target-value u0) ERR-INVALID-PARAMS)
    
    (ok (map-set project-metrics metric-id {
      project-id: project-id,
      metric-name: metric-name,
      target-value: target-value,
      actual-value: u0,
      measured: false
    }))
  )
)

;; Update Metric Value
(define-public (update-metric-value (metric-id uint) (actual-value uint))
  (let
    (
      (caller tx-sender)
      (metric (unwrap! (map-get? project-metrics metric-id) ERR-PROJECT-NOT-FOUND))
      (project (unwrap! (map-get? projects (get project-id metric)) ERR-PROJECT-NOT-FOUND))
    )
    (asserts! (is-eq caller (get ngo project)) ERR-NOT-AUTHORIZED)
    
    (ok (map-set project-metrics metric-id (merge metric {
      actual-value: actual-value,
      measured: true
    })))
  )
)

;; Submit Verification
(define-public (submit-verification
  (project-id uint)
  (success-rating uint)
  (outcome-data (string-utf8 500))
  )
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (verification-id (increment-verification-nonce))
    )
    (asserts! (is-verifier-authorized caller) ERR-NOT-VERIFIER)
    (asserts! (is-eq (get status project) STATUS-ACTIVE) ERR-PROJECT-NOT-ACTIVE)
    (asserts! (and (>= success-rating MIN-SUCCESS-RATING) (<= success-rating MAX-SUCCESS-RATING)) ERR-INVALID-PARAMS)
    
    (map-set verifications verification-id {
      project-id: project-id,
      verifier: caller,
      success-rating: success-rating,
      outcome-data: outcome-data,
      verified-at: stacks-block-height,
      approved: true
    })
    
    (map-set projects project-id (merge project {
      verified: true,
      verification-score: success-rating,
      status: (if (>= success-rating (get success-threshold project)) STATUS-COMPLETED STATUS-FAILED)
    }))
    
    (match (map-get? verifiers caller)
      verifier-data
        (map-set verifiers caller (merge verifier-data { verifications-count: (+ (get verifications-count verifier-data) u1) }))
      false
    )
    
    (ok verification-id)
  )
)

;; Claim Returns
(define-public (claim-returns (project-id uint))
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (investment (unwrap! (map-get? investments { project-id: project-id, investor: caller }) ERR-NO-INVESTMENT))
      (return-amount (unwrap! (calculate-return (get amount investment) (get return-rate project) (get verification-score project)) ERR-INVALID-AMOUNT))
    )
    (asserts! (is-eq (get status project) STATUS-COMPLETED) ERR-NOT-VERIFIED)
    (asserts! (get verified project) ERR-NOT-VERIFIED)
    (asserts! (not (get claimed investment)) ERR-ALREADY-CLAIMED)
    
    (try! (as-contract (stx-transfer? return-amount tx-sender caller)))
    
    (map-set investments { project-id: project-id, investor: caller } (merge investment {
      claimed: true,
      return-amount: return-amount
    }))
    
    (ok return-amount)
  )
)

;; Withdraw Remaining Funds (NGO)
(define-public (withdraw-remaining-funds (project-id uint))
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (balance (stx-get-balance (as-contract tx-sender)))
    )
    (asserts! (is-eq caller (get ngo project)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status project) STATUS-COMPLETED) ERR-NOT-VERIFIED)
    (asserts! (> balance u0) ERR-INSUFFICIENT-FUNDS)
    
    (try! (as-contract (stx-transfer? balance tx-sender caller)))
    
    (ok balance)
  )
)

;; Refund Failed Project
(define-public (request-refund (project-id uint))
  (let
    (
      (caller tx-sender)
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (investment (unwrap! (map-get? investments { project-id: project-id, investor: caller }) ERR-NO-INVESTMENT))
      (refund-amount (get amount investment))
    )
    (asserts! (is-eq (get status project) STATUS-FAILED) ERR-INVALID-STATUS)
    (asserts! (not (get claimed investment)) ERR-ALREADY-CLAIMED)
    (asserts! (> refund-amount u0) ERR-INVALID-AMOUNT)
    
    (try! (as-contract (stx-transfer? refund-amount tx-sender caller)))
    
    (map-set investments { project-id: project-id, investor: caller } (merge investment {
      claimed: true,
      return-amount: u0
    }))
    
    (ok refund-amount)
  )
)

;; Deactivate NGO (Admin)
(define-public (deactivate-ngo (ngo-address principal))
  (let
    (
      (ngo-data (unwrap! (map-get? ngos ngo-address) ERR-NGO-NOT-REGISTERED))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set ngos ngo-address (merge ngo-data { active: false })))
  )
)

;; Revoke Verifier Authorization
(define-public (revoke-verifier (verifier-address principal))
  (let
    (
      (verifier-data (unwrap! (map-get? verifiers verifier-address) ERR-NOT-VERIFIER))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set verifiers verifier-address (merge verifier-data { authorized: false })))
  )
)

;; title: impact-bond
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

