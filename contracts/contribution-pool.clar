;; ParentDAO Contribution Pool Contract
;; This contract manages parent contributions and fund allocation for school projects

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u100))
(define-constant ERR_NOT_AUTHORIZED (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_PARENT_NOT_FOUND (err u104))
(define-constant ERR_PARENT_EXISTS (err u105))
(define-constant ERR_INVALID_INPUT (err u106))
(define-constant ERR_POOL_PAUSED (err u107))
(define-constant ERR_CONTRIBUTION_TOO_LOW (err u108))
(define-constant ERR_CONTRIBUTION_TOO_HIGH (err u109))
(define-constant ERR_TRANSFER_FAILED (err u110))

;; Pool configuration constants
(define-constant MIN_CONTRIBUTION u100000) ;; 0.1 STX minimum
(define-constant MAX_CONTRIBUTION u100000000) ;; 100 STX maximum per contribution
(define-constant REGISTRATION_FEE u50000) ;; 0.05 STX registration fee

;; Data variables
(define-data-var total-pool-amount uint u0)
(define-data-var total-parents uint u0)
(define-data-var total-contributions uint u0)
(define-data-var pool-active bool true)
(define-data-var emergency-mode bool false)
(define-data-var withdrawal-limit uint u10000000) ;; 10 STX max withdrawal

;; Data maps
(define-map parents principal {
  name: (string-ascii 50),
  description: (string-ascii 200),
  child-info: (string-ascii 100),
  total-contributed: uint,
  contribution-count: uint,
  registration-date: uint,
  active: bool
})

(define-map parent-contributions {parent: principal, contribution-id: uint} {
  amount: uint,
  timestamp: uint,
  purpose: (string-ascii 100)
})

(define-map contribution-counter principal uint)
(define-map authorized-withdrawers principal bool)
(define-map pool-statistics (string-ascii 20) uint)


;; Authorization functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-withdrawer)
  (default-to false (map-get? authorized-withdrawers tx-sender))
)


;; Utility functions
(define-private (get-current-time)
  stacks-block-height
)

(define-private (increment-stat (stat-name (string-ascii 20)))
  (map-set pool-statistics stat-name (+ (default-to u0 (map-get? pool-statistics stat-name)) u1))
)

(define-private (get-next-contribution-id (parent principal))
  (let ((current-count (default-to u0 (map-get? contribution-counter parent))))
    (begin
      (map-set contribution-counter parent (+ current-count u1))
      (+ current-count u1)
    )
  )
)

;; Read-only functions
(define-read-only (get-parent-info (parent principal))
  (map-get? parents parent)
)

(define-read-only (get-total-pool-amount)
  (ok (var-get total-pool-amount))
)

(define-read-only (get-total-parents)
  (ok (var-get total-parents))
)

(define-read-only (get-total-contributions)
  (ok (var-get total-contributions))
)

(define-read-only (is-parent-registered (parent principal))
  (is-some (map-get? parents parent))
)

(define-read-only (get-parent-contribution-history (parent principal) (contribution-id uint))
  (map-get? parent-contributions {parent: parent, contribution-id: contribution-id})
)

(define-read-only (get-pool-statistics (stat-name (string-ascii 20)))
  (ok (default-to u0 (map-get? pool-statistics stat-name)))
)

(define-read-only (is-pool-active)
  (ok (var-get pool-active))
)

(define-read-only (is-emergency-mode)
  (ok (var-get emergency-mode))
)

(define-read-only (get-withdrawal-limit)
  (ok (var-get withdrawal-limit))
)

;; Parent registration
(define-public (register-parent (name (string-ascii 50)) (description (string-ascii 200)) (child-info (string-ascii 100)))
  (begin
    (asserts! (var-get pool-active) ERR_POOL_PAUSED)
    (asserts! (not (is-some (map-get? parents tx-sender))) ERR_PARENT_EXISTS)
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    (asserts! (> (len description) u0) ERR_INVALID_INPUT)
    (asserts! (> (len child-info) u0) ERR_INVALID_INPUT)
    
    ;; Transfer registration fee to contract
    (try! (stx-transfer? REGISTRATION_FEE tx-sender (as-contract tx-sender)))
    
    ;; Create parent record
    (map-set parents tx-sender {
      name: name,
      description: description,
      child-info: child-info,
      total-contributed: u0,
      contribution-count: u0,
      registration-date: (get-current-time),
      active: true
    })
    
    ;; Update statistics
    (var-set total-parents (+ (var-get total-parents) u1))
    (var-set total-pool-amount (+ (var-get total-pool-amount) REGISTRATION_FEE))
    (increment-stat "registrations")
    
    ;; Emit event
    (print {event: "parent-registered", parent: tx-sender, name: name})
    
    (ok true)
  )
)

;; Make a contribution to the pool
(define-public (contribute (amount uint) (purpose (string-ascii 100)))
  (begin
    (asserts! (var-get pool-active) ERR_POOL_PAUSED)
    (asserts! (is-some (map-get? parents tx-sender)) ERR_PARENT_NOT_FOUND)
    (asserts! (>= amount MIN_CONTRIBUTION) ERR_CONTRIBUTION_TOO_LOW)
    (asserts! (<= amount MAX_CONTRIBUTION) ERR_CONTRIBUTION_TOO_HIGH)
    (asserts! (> (len purpose) u0) ERR_INVALID_INPUT)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update parent record
    (let ((parent-data (unwrap! (map-get? parents tx-sender) ERR_PARENT_NOT_FOUND))
          (contribution-id (get-next-contribution-id tx-sender)))
      
      ;; Update parent totals
      (map-set parents tx-sender (merge parent-data {
        total-contributed: (+ (get total-contributed parent-data) amount),
        contribution-count: (+ (get contribution-count parent-data) u1)
      }))
      
      ;; Record contribution details
      (map-set parent-contributions {parent: tx-sender, contribution-id: contribution-id} {
        amount: amount,
        timestamp: (get-current-time),
        purpose: purpose
      })
      
      ;; Update global statistics
      (var-set total-pool-amount (+ (var-get total-pool-amount) amount))
      (var-set total-contributions (+ (var-get total-contributions) u1))
      (increment-stat "contributions")
      
      ;; Emit event
      (print {event: "contribution-made", parent: tx-sender, amount: amount, purpose: purpose})
      
      (ok contribution-id)
    )
  )
)

;; Withdraw funds from pool (admin only)
(define-public (withdraw-funds (amount uint) (recipient principal) (purpose (string-ascii 100)))
  (begin
    (asserts! (or (is-owner) (is-authorized-withdrawer)) ERR_OWNER_ONLY)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (var-get withdrawal-limit)) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (var-get total-pool-amount)) ERR_INSUFFICIENT_FUNDS)
    (asserts! (> (len purpose) u0) ERR_INVALID_INPUT)
    
    ;; Transfer funds from contract to recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update pool amount
    (var-set total-pool-amount (- (var-get total-pool-amount) amount))
    (increment-stat "withdrawals")
    
    ;; Emit event
    (print {event: "funds-withdrawn", amount: amount, recipient: recipient, purpose: purpose})
    
    (ok amount)
  )
)

;; Emergency refund (emergency mode only)
(define-public (emergency-refund (parent principal) (amount uint))
  (begin
    (asserts! (var-get emergency-mode) ERR_NOT_AUTHORIZED)
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (is-some (map-get? parents parent)) ERR_PARENT_NOT_FOUND)
    (asserts! (<= amount (var-get total-pool-amount)) ERR_INSUFFICIENT_FUNDS)
    
    ;; Transfer refund to parent
    (try! (as-contract (stx-transfer? amount tx-sender parent)))
    
    ;; Update pool amount
    (var-set total-pool-amount (- (var-get total-pool-amount) amount))
    (increment-stat "refunds")
    
    (ok amount)
  )
)

;; Admin functions
(define-public (pause-pool)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set pool-active false)
    (ok true)
  )
)

(define-public (resume-pool)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set pool-active true)
    (ok true)
  )
)

(define-public (activate-emergency-mode)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set emergency-mode true)
    (var-set pool-active false)
    (ok true)
  )
)

(define-public (deactivate-emergency-mode)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set emergency-mode false)
    (var-set pool-active true)
    (ok true)
  )
)

(define-public (set-withdrawal-limit (new-limit uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (> new-limit u0) ERR_INVALID_AMOUNT)
    (var-set withdrawal-limit new-limit)
    (ok true)
  )
)

(define-public (add-authorized-withdrawer (withdrawer principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-set authorized-withdrawers withdrawer true)
    (ok true)
  )
)

(define-public (remove-authorized-withdrawer (withdrawer principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-delete authorized-withdrawers withdrawer)
    (ok true)
  )
)

(define-public (deactivate-parent (parent principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    (let ((parent-data (unwrap! (map-get? parents parent) ERR_PARENT_NOT_FOUND)))
      (map-set parents parent (merge parent-data {active: false}))
      (ok true)
    )
  )
)

(define-public (reactivate-parent (parent principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    (let ((parent-data (unwrap! (map-get? parents parent) ERR_PARENT_NOT_FOUND)))
      (map-set parents parent (merge parent-data {active: true}))
      (ok true)
    )
  )
)

;; Initialize contract with default statistics
(define-public (initialize-pool)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    ;; Initialize statistics
    (map-set pool-statistics "registrations" u0)
    (map-set pool-statistics "contributions" u0)
    (map-set pool-statistics "withdrawals" u0)
    (map-set pool-statistics "refunds" u0)
    
    (ok true)
  )
)

;; title: contribution-pool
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

