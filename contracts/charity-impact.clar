;; Charity Impact Tracker Smart Contract
;; A decentralized platform for transparent charitable donations with proof-of-impact verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-campaign-not-found (err u101))
(define-constant err-campaign-inactive (err u102))
(define-constant err-campaign-expired (err u103))
(define-constant err-insufficient-amount (err u104))
(define-constant err-goal-not-reached (err u105))
(define-constant err-already-refunded (err u106))
(define-constant err-no-donation-found (err u107))
(define-constant err-invalid-deadline (err u108))
(define-constant err-invalid-goal (err u109))
(define-constant err-evidence-not-found (err u110))
(define-constant err-already-verified (err u111))
(define-constant err-already-voted (err u112))
(define-constant err-funds-not-releasable (err u113))
(define-constant err-already-released (err u114))
(define-constant err-transfer-failed (err u115))
(define-constant err-campaign-still-active (err u116))
(define-constant err-not-creator (err u117))
(define-constant err-goal-already-reached (err u118))

(define-constant min-verification-votes u3)
(define-constant verification-threshold u60) ;; 60% approval required
(define-constant min-campaign-duration u1000) ;; Minimum blocks
(define-constant max-campaign-duration u52560) ;; Maximum blocks (~1 year)

;; Data Variables
(define-data-var campaign-nonce uint u0)
(define-data-var evidence-nonce uint u0)

;; Campaign data structure
(define-map campaigns
  { campaign-id: uint }
  {
    creator: principal,
    goal-amount: uint,
    current-amount: uint,
    deadline: uint,
    description: (string-ascii 500),
    is-active: bool,
    goal-reached: bool,
    funds-released: bool,
    evidence-count: uint,
    verified-evidence-count: uint,
    created-at: uint
  }
)

;; Donation records
(define-map donations
  { donor: principal, campaign-id: uint }
  {
    amount: uint,
    timestamp: uint,
    refunded: bool
  }
)

;; Evidence submissions
(define-map evidence-records
  { evidence-id: uint }
  {
    campaign-id: uint,
    submitter: principal,
    evidence-hash: (string-ascii 256),
    description: (string-ascii 500),
    timestamp: uint,
    verification-votes: uint,
    rejection-votes: uint,
    is-verified: bool,
    total-voters: uint
  }
)

;; Track verification votes to prevent double voting
(define-map verification-votes
  { evidence-id: uint, voter: principal }
  { voted: bool, vote-type: bool } ;; true = approve, false = reject
)

;; Track campaign evidence IDs
(define-map campaign-evidence
  { campaign-id: uint, evidence-index: uint }
  { evidence-id: uint }
)

;; Track total donations per campaign
(define-map campaign-donation-count
  { campaign-id: uint }
  { count: uint }
)

;; Private helper functions

(define-private (calculate-verification-percentage (approve-votes uint) (reject-votes uint))
  (let
    (
      (total-votes (+ approve-votes reject-votes))
    )
    (if (is-eq total-votes u0)
      u0
      (* (/ (* approve-votes u100) total-votes) u1)
    )
  )
)

;; Public functions

;; Create a new charity campaign
(define-public (create-campaign (goal-amount uint) (deadline uint) (description (string-ascii 500)))
  (let
    (
      (campaign-id (+ (var-get campaign-nonce) u1))
      (current-height stacks-block-height)
      (campaign-duration (- deadline current-height))
    )
    (asserts! (> goal-amount u0) err-invalid-goal)
    (asserts! (> deadline current-height) err-invalid-deadline)
    (asserts! (>= campaign-duration min-campaign-duration) err-invalid-deadline)
    (asserts! (<= campaign-duration max-campaign-duration) err-invalid-deadline)
    
    (map-set campaigns
      { campaign-id: campaign-id }
      {
        creator: tx-sender,
        goal-amount: goal-amount,
        current-amount: u0,
        deadline: deadline,
        description: description,
        is-active: true,
        goal-reached: false,
        funds-released: false,
        evidence-count: u0,
        verified-evidence-count: u0,
        created-at: current-height
      }
    )
    
    (map-set campaign-donation-count
      { campaign-id: campaign-id }
      { count: u0 }
    )
    
    (var-set campaign-nonce campaign-id)
    (ok campaign-id)
  )
)

;; Donate to a campaign
(define-public (donate (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
      (existing-donation (default-to 
        { amount: u0, timestamp: u0, refunded: false }
        (map-get? donations { donor: tx-sender, campaign-id: campaign-id })
      ))
      (new-amount (+ (get current-amount campaign) amount))
      (donation-count (default-to { count: u0 } (map-get? campaign-donation-count { campaign-id: campaign-id })))
    )
    (asserts! (get is-active campaign) err-campaign-inactive)
    (asserts! (< stacks-block-height (get deadline campaign)) err-campaign-expired)
    (asserts! (> amount u0) err-insufficient-amount)
    
    ;; Transfer STX from donor to contract
    (unwrap! (stx-transfer? amount tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Update or create donation record
    (map-set donations
      { donor: tx-sender, campaign-id: campaign-id }
      {
        amount: (+ (get amount existing-donation) amount),
        timestamp: stacks-block-height,
        refunded: false
      }
    )
    
    ;; Update campaign
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        current-amount: new-amount,
        goal-reached: (>= new-amount (get goal-amount campaign))
      })
    )
    
    ;; Increment donation count
    (map-set campaign-donation-count
      { campaign-id: campaign-id }
      { count: (+ (get count donation-count) u1) }
    )
    
    (ok true)
  )
)

;; Submit evidence of impact
(define-public (submit-evidence (campaign-id uint) (evidence-hash (string-ascii 256)) (description (string-ascii 500)))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
      (evidence-id (+ (var-get evidence-nonce) u1))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-not-creator)
    (asserts! (get goal-reached campaign) err-goal-not-reached)
    
    (map-set evidence-records
      { evidence-id: evidence-id }
      {
        campaign-id: campaign-id,
        submitter: tx-sender,
        evidence-hash: evidence-hash,
        description: description,
        timestamp: stacks-block-height,
        verification-votes: u0,
        rejection-votes: u0,
        is-verified: false,
        total-voters: u0
      }
    )
    
    ;; Link evidence to campaign
    (map-set campaign-evidence
      { campaign-id: campaign-id, evidence-index: (get evidence-count campaign) }
      { evidence-id: evidence-id }
    )
    
    ;; Update campaign evidence count
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        evidence-count: (+ (get evidence-count campaign) u1)
      })
    )
    
    (var-set evidence-nonce evidence-id)
    (ok evidence-id)
  )
)

;; Verify evidence through community voting
(define-public (verify-evidence (evidence-id uint) (approve bool))
  (let
    (
      (evidence (unwrap! (map-get? evidence-records { evidence-id: evidence-id }) err-evidence-not-found))
      (existing-vote (map-get? verification-votes { evidence-id: evidence-id, voter: tx-sender }))
      (campaign (unwrap! (map-get? campaigns { campaign-id: (get campaign-id evidence) }) err-campaign-not-found))
    )
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (not (get is-verified evidence)) err-already-verified)
    
    ;; Record vote
    (map-set verification-votes
      { evidence-id: evidence-id, voter: tx-sender }
      { voted: true, vote-type: approve }
    )
    
    ;; Update evidence record
    (let
      (
        (new-approve-votes (if approve (+ (get verification-votes evidence) u1) (get verification-votes evidence)))
        (new-reject-votes (if approve (get rejection-votes evidence) (+ (get rejection-votes evidence) u1)))
        (new-total-voters (+ (get total-voters evidence) u1))
        (verification-percentage (calculate-verification-percentage new-approve-votes new-reject-votes))
        (is-now-verified (and 
          (>= new-total-voters min-verification-votes)
          (>= verification-percentage verification-threshold)
        ))
      )
      (map-set evidence-records
        { evidence-id: evidence-id }
        (merge evidence {
          verification-votes: new-approve-votes,
          rejection-votes: new-reject-votes,
          total-voters: new-total-voters,
          is-verified: is-now-verified
        })
      )
      
      ;; Update campaign verified evidence count if newly verified
      (if is-now-verified
        (map-set campaigns
          { campaign-id: (get campaign-id evidence) }
          (merge campaign {
            verified-evidence-count: (+ (get verified-evidence-count campaign) u1)
          })
        )
        true
      )
      
      (ok is-now-verified)
    )
  )
)

;; Release funds to NGO after verification
(define-public (release-funds (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-not-creator)
    (asserts! (get goal-reached campaign) err-goal-not-reached)
    (asserts! (not (get funds-released campaign)) err-already-released)
    (asserts! (>= (get verified-evidence-count campaign) u1) err-funds-not-releasable)
    
    ;; Transfer funds to campaign creator
    (unwrap! 
      (as-contract (stx-transfer? (get current-amount campaign) tx-sender (get creator campaign)))
      err-transfer-failed
    )
    
    ;; Mark campaign as funds released
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign {
        funds-released: true,
        is-active: false
      })
    )
    
    (ok true)
  )
)

;; Request refund if campaign fails
(define-public (request-refund (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
      (donation (unwrap! (map-get? donations { donor: tx-sender, campaign-id: campaign-id }) err-no-donation-found))
      (is-expired (>= stacks-block-height (get deadline campaign)))
      (refund-amount (get amount donation))
      (refund-recipient tx-sender)
    )
    (asserts! (not (get refunded donation)) err-already-refunded)
    (asserts! (or
      (and is-expired (not (get goal-reached campaign)))
      (and (not (get is-active campaign)) (not (get goal-reached campaign)))
    ) err-campaign-still-active)
    
    ;; Transfer refund to donor
    (unwrap! 
      (as-contract (stx-transfer? refund-amount tx-sender refund-recipient))
      err-transfer-failed
    )
    
    ;; Mark donation as refunded
    (map-set donations
      { donor: tx-sender, campaign-id: campaign-id }
      (merge donation { refunded: true })
    )
    
    (ok true)
  )
)

;; Cancel campaign (only by creator, before goal reached)
(define-public (cancel-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-campaign-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-not-creator)
    (asserts! (not (get goal-reached campaign)) err-goal-already-reached)
    (asserts! (get is-active campaign) err-campaign-inactive)
    
    ;; Deactivate campaign
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { is-active: false })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get campaign details
(define-read-only (get-campaign-details (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

;; Get donation information
(define-read-only (get-donation-info (donor principal) (campaign-id uint))
  (map-get? donations { donor: donor, campaign-id: campaign-id })
)

;; Get evidence status
(define-read-only (get-evidence-status (evidence-id uint))
  (map-get? evidence-records { evidence-id: evidence-id })
)

;; Check if funds can be released
(define-read-only (can-release-funds (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (ok (and
        (get goal-reached campaign)
        (not (get funds-released campaign))
        (>= (get verified-evidence-count campaign) u1)
      ))
    err-campaign-not-found
  )
)

;; Get total donation count for campaign
(define-read-only (get-campaign-donation-count (campaign-id uint))
  (match (map-get? campaign-donation-count { campaign-id: campaign-id })
    count-data (ok (get count count-data))
    (ok u0)
  )
)

;; Get current campaign count
(define-read-only (get-total-campaigns)
  (ok (var-get campaign-nonce))
)

;; Get evidence by campaign and index
(define-read-only (get-campaign-evidence-id (campaign-id uint) (evidence-index uint))
  (map-get? campaign-evidence { campaign-id: campaign-id, evidence-index: evidence-index })
)

;; Check if voter has voted on evidence
(define-read-only (has-voted (evidence-id uint) (voter principal))
  (is-some (map-get? verification-votes { evidence-id: evidence-id, voter: voter }))
)

;; Get verification vote details
(define-read-only (get-vote-details (evidence-id uint) (voter principal))
  (map-get? verification-votes { evidence-id: evidence-id, voter: voter })
)

;; Calculate if campaign deadline passed
(define-read-only (is-expired (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign (ok (>= stacks-block-height (get deadline campaign)))
    err-campaign-not-found
  )
)

;; Get campaign progress percentage
(define-read-only (get-campaign-progress (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (ok (* (/ (* (get current-amount campaign) u100) (get goal-amount campaign)) u1))
    err-campaign-not-found
  )
)

;; title: charity-impact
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

