;; CineFund - Decentralized Film Crowdfunding Platform
;; A smart contract for film crowdfunding with profit-sharing mechanisms

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-deadline-passed (err u104))
(define-constant err-campaign-not-active (err u105))
(define-constant err-campaign-not-funded (err u106))
(define-constant err-goal-not-met (err u107))
(define-constant err-already-claimed (err u108))
(define-constant err-no-contribution (err u109))
(define-constant err-transfer-failed (err u110))
(define-constant err-campaign-funded (err u111))
(define-constant err-invalid-deadline (err u112))
(define-constant err-unauthorized (err u113))
(define-constant err-invalid-status (err u114))
(define-constant err-nothing-to-claim (err u115))

(define-constant min-funding-amount u1000000) ;; 1 STX in microSTX
(define-constant platform-fee-percentage u5) ;; 5% platform fee
(define-constant min-campaign-duration u144) ;; ~1 day in blocks

;; Data Variables
(define-data-var campaign-counter uint u0)
(define-data-var platform-fee-collected uint u0)
(define-data-var contract-paused bool false)

;; Campaign status enumeration
(define-constant status-active u1)
(define-constant status-funded u2)
(define-constant status-failed u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)

;; Data Maps
(define-map campaigns
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    deadline: uint,
    total-raised: uint,
    total-backers: uint,
    status: uint,
    created-at: uint,
    total-revenue: uint,
    total-profit-distributed: uint,
    min-contribution: uint,
    max-contribution: uint
  }
)

(define-map contributions
  { campaign-id: uint, backer: principal }
  {
    amount: uint,
    contributed-at: uint,
    refunded: bool
  }
)

(define-map profit-claims
  { campaign-id: uint, backer: principal }
  uint ;; total claimed amount
)

(define-map campaign-backers
  { campaign-id: uint, backer-index: uint }
  principal
)

(define-map backer-indices
  { campaign-id: uint, backer: principal }
  uint
)

(define-map revenue-reports
  { campaign-id: uint, report-index: uint }
  {
    amount: uint,
    reported-at: uint,
    reporter: principal
  }
)

(define-map campaign-revenue-count
  uint
  uint
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percentage) u100)
)

(define-private (calculate-net-amount (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (is-campaign-expired (deadline uint))
  (> stacks-block-height deadline)
)

(define-private (add-backer-to-campaign (campaign-id uint) (backer principal))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) false))
      (existing-index (map-get? backer-indices { campaign-id: campaign-id, backer: backer }))
    )
    (if (is-none existing-index)
      (let
        (
          (current-backers (get total-backers campaign))
        )
        (map-set backer-indices
          { campaign-id: campaign-id, backer: backer }
          current-backers
        )
        (map-set campaign-backers
          { campaign-id: campaign-id, backer-index: current-backers }
          backer
        )
        (map-set campaigns campaign-id
          (merge campaign { total-backers: (+ current-backers u1) })
        )
        true
      )
      true
    )
  )
)

;; Read-Only Functions
(define-read-only (get-campaign-details (campaign-id uint))
  (ok (map-get? campaigns campaign-id))
)

(define-read-only (get-contribution (campaign-id uint) (backer principal))
  (ok (map-get? contributions { campaign-id: campaign-id, backer: backer }))
)

(define-read-only (get-campaign-status (campaign-id uint))
  (ok (get status (unwrap! (map-get? campaigns campaign-id) err-not-found)))
)

(define-read-only (get-total-campaigns)
  (ok (var-get campaign-counter))
)

(define-read-only (get-platform-fees)
  (ok (var-get platform-fee-collected))
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

(define-read-only (get-total-backers (campaign-id uint))
  (ok (get total-backers (unwrap! (map-get? campaigns campaign-id) err-not-found)))
)

(define-read-only (get-backer-by-index (campaign-id uint) (backer-index uint))
  (ok (map-get? campaign-backers { campaign-id: campaign-id, backer-index: backer-index }))
)

(define-read-only (get-claimed-profit (campaign-id uint) (backer principal))
  (ok (default-to u0 (map-get? profit-claims { campaign-id: campaign-id, backer: backer })))
)

(define-read-only (get-claimable-profit (campaign-id uint) (backer principal))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution (unwrap! (map-get? contributions { campaign-id: campaign-id, backer: backer }) err-no-contribution))
      (total-revenue (get total-revenue campaign))
      (total-raised (get total-raised campaign))
      (contribution-amount (get amount contribution))
      (already-claimed (default-to u0 (map-get? profit-claims { campaign-id: campaign-id, backer: backer })))
    )
    (if (is-eq total-raised u0)
      (ok u0)
      (let
        (
          (backer-share (/ (* total-revenue contribution-amount) total-raised))
          (claimable (if (> backer-share already-claimed)
                       (- backer-share already-claimed)
                       u0))
        )
        (ok claimable)
      )
    )
  )
)

(define-read-only (get-revenue-report (campaign-id uint) (report-index uint))
  (ok (map-get? revenue-reports { campaign-id: campaign-id, report-index: report-index }))
)

(define-read-only (get-total-revenue-reports (campaign-id uint))
  (ok (default-to u0 (map-get? campaign-revenue-count campaign-id)))
)

;; Public Functions
(define-public (create-campaign 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (funding-goal uint)
    (duration uint)
    (min-contribution uint)
    (max-contribution uint)
  )
  (let
    (
      (campaign-id (+ (var-get campaign-counter) u1))
      (deadline (+ stacks-block-height duration))
    )
    (asserts! (not (var-get contract-paused)) err-invalid-status)
    (asserts! (>= funding-goal min-funding-amount) err-invalid-amount)
    (asserts! (>= duration min-campaign-duration) err-invalid-deadline)
    (asserts! (>= min-contribution min-funding-amount) err-invalid-amount)
    (asserts! (or (is-eq max-contribution u0) (>= max-contribution min-contribution)) err-invalid-amount)
    
    (map-set campaigns campaign-id
      {
        creator: tx-sender,
        title: title,
        description: description,
        funding-goal: funding-goal,
        deadline: deadline,
        total-raised: u0,
        total-backers: u0,
        status: status-active,
        created-at: stacks-block-height,
        total-revenue: u0,
        total-profit-distributed: u0,
        min-contribution: min-contribution,
        max-contribution: max-contribution
      }
    )
    
    (var-set campaign-counter campaign-id)
    (ok campaign-id)
  )
)

(define-public (contribute (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (existing-contribution (map-get? contributions { campaign-id: campaign-id, backer: tx-sender }))
      (current-contribution (match existing-contribution
                             contrib (get amount contrib)
                             u0))
      (new-total (+ current-contribution amount))
      (campaign-total (+ (get total-raised campaign) amount))
      (min-contrib (get min-contribution campaign))
      (max-contrib (get max-contribution campaign))
    )
    (asserts! (not (var-get contract-paused)) err-invalid-status)
    (asserts! (is-eq (get status campaign) status-active) err-campaign-not-active)
    (asserts! (not (is-campaign-expired (get deadline campaign))) err-deadline-passed)
    (asserts! (>= amount min-contrib) err-invalid-amount)
    (asserts! (or (is-eq max-contrib u0) (<= new-total max-contrib)) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set contributions
      { campaign-id: campaign-id, backer: tx-sender }
      {
        amount: new-total,
        contributed-at: stacks-block-height,
        refunded: false
      }
    )
    
    (asserts! (add-backer-to-campaign campaign-id tx-sender) err-transfer-failed)
    
    (let
      (
        (updated-status (if (>= campaign-total (get funding-goal campaign))
                          status-funded
                          status-active))
      )
      (map-set campaigns campaign-id
        (merge campaign {
          total-raised: campaign-total,
          status: updated-status
        })
      )
      (ok true)
    )
  )
)

(define-public (claim-refund (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution (unwrap! (map-get? contributions { campaign-id: campaign-id, backer: tx-sender }) err-no-contribution))
      (amount (get amount contribution))
      (refunded (get refunded contribution))
    )
    (asserts! (not refunded) err-already-claimed)
    (asserts! (or 
                (is-eq (get status campaign) status-failed)
                (is-eq (get status campaign) status-cancelled)
                (and 
                  (is-campaign-expired (get deadline campaign))
                  (< (get total-raised campaign) (get funding-goal campaign))
                )
              )
              err-goal-not-met)
    
    (map-set contributions
      { campaign-id: campaign-id, backer: tx-sender }
      (merge contribution { refunded: true })
    )
    
    (as-contract (stx-transfer? amount tx-sender (unwrap! (some tx-sender) err-transfer-failed)))
  )
)

(define-public (report-revenue (campaign-id uint) (revenue-amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (report-count (default-to u0 (map-get? campaign-revenue-count campaign-id)))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) status-funded) err-campaign-not-funded)
    (asserts! (> revenue-amount u0) err-invalid-amount)
    
    (map-set revenue-reports
      { campaign-id: campaign-id, report-index: report-count }
      {
        amount: revenue-amount,
        reported-at: stacks-block-height,
        reporter: tx-sender
      }
    )
    
    (map-set campaign-revenue-count campaign-id (+ report-count u1))
    
    (map-set campaigns campaign-id
      (merge campaign {
        total-revenue: (+ (get total-revenue campaign) revenue-amount)
      })
    )
    
    (ok true)
  )
)

(define-public (claim-profit (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution (unwrap! (map-get? contributions { campaign-id: campaign-id, backer: tx-sender }) err-no-contribution))
      (claimable (unwrap! (get-claimable-profit campaign-id tx-sender) err-nothing-to-claim))
      (already-claimed (default-to u0 (map-get? profit-claims { campaign-id: campaign-id, backer: tx-sender })))
    )
    (asserts! (is-eq (get status campaign) status-funded) err-campaign-not-funded)
    (asserts! (> claimable u0) err-nothing-to-claim)
    (asserts! (not (get refunded contribution)) err-already-claimed)
    
    (map-set profit-claims
      { campaign-id: campaign-id, backer: tx-sender }
      (+ already-claimed claimable)
    )
    
    (map-set campaigns campaign-id
      (merge campaign {
        total-profit-distributed: (+ (get total-profit-distributed campaign) claimable)
      })
    )
    
    (as-contract (stx-transfer? claimable tx-sender (unwrap! (some tx-sender) err-transfer-failed)))
  )
)

(define-public (cancel-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) status-active) err-campaign-not-active)
    (asserts! (is-eq (get total-raised campaign) u0) err-campaign-funded)
    
    (map-set campaigns campaign-id
      (merge campaign { status: status-cancelled })
    )
    
    (ok true)
  )
)

(define-public (finalize-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) status-funded) err-campaign-not-funded)
    
    (map-set campaigns campaign-id
      (merge campaign { status: status-completed })
    )
    
    (ok true)
  )
)

(define-public (mark-campaign-failed (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq (get status campaign) status-active) err-campaign-not-active)
    (asserts! (is-campaign-expired (get deadline campaign)) err-deadline-passed)
    (asserts! (< (get total-raised campaign) (get funding-goal campaign)) err-campaign-funded)
    
    (map-set campaigns campaign-id
      (merge campaign { status: status-failed })
    )
    
    (ok true)
  )
)

(define-public (withdraw-platform-fees)
  (let
    (
      (fees (var-get platform-fee-collected))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-invalid-amount)
    
    (var-set platform-fee-collected u0)
    (as-contract (stx-transfer? fees tx-sender contract-owner))
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; title: cinefund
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

