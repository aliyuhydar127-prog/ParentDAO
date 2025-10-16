;; ParentDAO Governance Contract
;; This contract manages proposal creation, voting, and governance for school funding decisions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u200))
(define-constant ERR_NOT_AUTHORIZED (err u201))
(define-constant ERR_INVALID_AMOUNT (err u202))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u203))
(define-constant ERR_PROPOSAL_EXISTS (err u204))
(define-constant ERR_INVALID_INPUT (err u205))
(define-constant ERR_VOTING_CLOSED (err u206))
(define-constant ERR_ALREADY_VOTED (err u207))
(define-constant ERR_VOTING_ACTIVE (err u208))
(define-constant ERR_INSUFFICIENT_VOTING_POWER (err u209))
(define-constant ERR_PROPOSAL_NOT_APPROVED (err u210))
(define-constant ERR_PROPOSAL_ALREADY_EXECUTED (err u211))
(define-constant ERR_EXECUTION_DELAY_NOT_MET (err u212))

;; Governance configuration constants
(define-constant VOTING_DURATION u144) ;; ~1 day in blocks
(define-constant EXECUTION_DELAY u72) ;; ~12 hours delay before execution
(define-constant MIN_VOTING_POWER u100000) ;; 0.1 STX minimum to create proposal
(define-constant QUORUM_THRESHOLD u500000) ;; 0.5 STX minimum total voting power for valid proposal

;; Proposal status constants
(define-constant PROPOSAL_STATUS_ACTIVE "active")
(define-constant PROPOSAL_STATUS_APPROVED "approved")
(define-constant PROPOSAL_STATUS_REJECTED "rejected")
(define-constant PROPOSAL_STATUS_EXECUTED "executed")
(define-constant PROPOSAL_STATUS_CANCELLED "cancelled")

;; Data variables
(define-data-var proposal-counter uint u0)
(define-data-var governance-active bool true)
(define-data-var total-voting-power uint u0)
(define-data-var min-proposal-amount uint u1000000) ;; 1 STX minimum proposal
(define-data-var max-proposal-amount uint u50000000) ;; 50 STX maximum proposal

;; Data maps
(define-map proposals uint {
  title: (string-ascii 100),
  description: (string-ascii 500),
  amount: uint,
  proposer: principal,
  start-block: uint,
  end-block: uint,
  votes-for: uint,
  votes-against: uint,
  status: (string-ascii 20),
  execution-block: uint,
  executed: bool
})

(define-map parent-voting-power principal uint)
(define-map proposal-votes {proposal-id: uint, voter: principal} {
  vote: bool,
  power: uint,
  timestamp: uint
})

(define-map proposal-execution {proposal-id: uint} {
  executed-by: principal,
  execution-timestamp: uint,
  transaction-hash: (optional (buff 32))
})

(define-map governance-statistics (string-ascii 20) uint)
(define-map authorized-executors principal bool)


;; Authorization functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-executor)
  (default-to false (map-get? authorized-executors tx-sender))
)


;; Utility functions
(define-private (get-current-time)
  stacks-block-height
)

(define-private (increment-stat (stat-name (string-ascii 20)))
  (map-set governance-statistics stat-name (+ (default-to u0 (map-get? governance-statistics stat-name)) u1))
)

(define-private (get-next-proposal-id)
  (let ((current-id (var-get proposal-counter)))
    (begin
      (var-set proposal-counter (+ current-id u1))
      (+ current-id u1)
    )
  )
)

;; Read-only functions
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-total-proposals)
  (ok (var-get proposal-counter))
)

(define-read-only (get-voting-power (parent principal))
  (ok (default-to u0 (map-get? parent-voting-power parent)))
)

(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes {proposal-id: proposal-id, voter: voter})
)

(define-read-only (get-governance-statistics (stat-name (string-ascii 20)))
  (ok (default-to u0 (map-get? governance-statistics stat-name)))
)

(define-read-only (is-governance-active)
  (ok (var-get governance-active))
)

(define-read-only (get-proposal-execution-info (proposal-id uint))
  (map-get? proposal-execution {proposal-id: proposal-id})
)

(define-read-only (get-min-proposal-amount)
  (ok (var-get min-proposal-amount))
)

(define-read-only (get-max-proposal-amount)
  (ok (var-get max-proposal-amount))
)

(define-read-only (can-execute-proposal (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal-data 
      (let ((current-block (get-current-time))
            (execution-ready-block (+ (get end-block proposal-data) EXECUTION_DELAY)))
        (ok (and 
          (is-eq (get status proposal-data) PROPOSAL_STATUS_APPROVED)
          (not (get executed proposal-data))
          (>= current-block execution-ready-block)
        ))
      )
    (ok false)
  )
)

;; Update voting power (called by contribution pool contract or admin)
(define-public (update-voting-power (parent principal) (power uint))
  (begin
    (asserts! (or (is-owner) (is-authorized-executor)) ERR_OWNER_ONLY)
    
    ;; Update parent voting power
    (let ((old-power (default-to u0 (map-get? parent-voting-power parent)))
          (new-total (- (+ (var-get total-voting-power) power) old-power)))
      
      (map-set parent-voting-power parent power)
      (var-set total-voting-power new-total)
      
      (ok power)
    )
  )
)

;; Create a new proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount uint))
  (begin
    (asserts! (var-get governance-active) ERR_NOT_AUTHORIZED)
    (asserts! (> (len title) u0) ERR_INVALID_INPUT)
    (asserts! (> (len description) u0) ERR_INVALID_INPUT)
    (asserts! (>= amount (var-get min-proposal-amount)) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (var-get max-proposal-amount)) ERR_INVALID_AMOUNT)
    
    ;; Check voting power requirement
    (let ((proposer-power (default-to u0 (map-get? parent-voting-power tx-sender))))
      (asserts! (>= proposer-power MIN_VOTING_POWER) ERR_INSUFFICIENT_VOTING_POWER)
      
      ;; Create proposal
      (let ((proposal-id (get-next-proposal-id))
            (current-block (get-current-time))
            (end-block (+ current-block VOTING_DURATION)))
        
        (map-set proposals proposal-id {
          title: title,
          description: description,
          amount: amount,
          proposer: tx-sender,
          start-block: current-block,
          end-block: end-block,
          votes-for: u0,
          votes-against: u0,
          status: PROPOSAL_STATUS_ACTIVE,
          execution-block: u0,
          executed: false
        })
        
        ;; Update statistics
        (increment-stat "proposals-created")
        
        ;; Emit event
        (print {event: "proposal-created", proposal-id: proposal-id, proposer: tx-sender, title: title})
        
        (ok proposal-id)
      )
    )
  )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (support bool))
  (begin
    (asserts! (var-get governance-active) ERR_NOT_AUTHORIZED)
    
    ;; Check if proposal exists and voting is active
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
          (current-block (get-current-time))
          (voter-power (default-to u0 (map-get? parent-voting-power tx-sender))))
      
      ;; Validate voting conditions
      (asserts! (> voter-power u0) ERR_INSUFFICIENT_VOTING_POWER)
      (asserts! (<= current-block (get end-block proposal-data)) ERR_VOTING_CLOSED)
      (asserts! (is-eq (get status proposal-data) PROPOSAL_STATUS_ACTIVE) ERR_VOTING_CLOSED)
      (asserts! (is-none (map-get? proposal-votes {proposal-id: proposal-id, voter: tx-sender})) ERR_ALREADY_VOTED)
      
      ;; Record vote
      (map-set proposal-votes {proposal-id: proposal-id, voter: tx-sender} {
        vote: support,
        power: voter-power,
        timestamp: current-block
      })
      
      ;; Update proposal vote counts
      (let ((new-votes-for (if support (+ (get votes-for proposal-data) voter-power) (get votes-for proposal-data)))
            (new-votes-against (if support (get votes-against proposal-data) (+ (get votes-against proposal-data) voter-power))))
        
        (map-set proposals proposal-id (merge proposal-data {
          votes-for: new-votes-for,
          votes-against: new-votes-against
        }))
        
        ;; Update statistics
        (increment-stat "votes-cast")
        
        ;; Emit event
        (print {event: "vote-cast", proposal-id: proposal-id, voter: tx-sender, vote: support, power: voter-power})
        
        (ok true)
      )
    )
  )
)

;; Finalize proposal (close voting and determine result)
(define-public (finalize-proposal (proposal-id uint))
  (begin
    (asserts! (var-get governance-active) ERR_NOT_AUTHORIZED)
    
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
          (current-block (get-current-time)))
      
      ;; Check if voting period has ended
      (asserts! (> current-block (get end-block proposal-data)) ERR_VOTING_ACTIVE)
      (asserts! (is-eq (get status proposal-data) PROPOSAL_STATUS_ACTIVE) ERR_VOTING_CLOSED)
      
      ;; Determine result
      (let ((total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
            (votes-for (get votes-for proposal-data))
            (votes-against (get votes-against proposal-data)))
        
        ;; Check quorum
        (let ((new-status (if (and (>= total-votes QUORUM_THRESHOLD) (> votes-for votes-against))
                            PROPOSAL_STATUS_APPROVED
                            PROPOSAL_STATUS_REJECTED)))
          
          (map-set proposals proposal-id (merge proposal-data {
            status: new-status
          }))
          
          ;; Update statistics
          (if (is-eq new-status PROPOSAL_STATUS_APPROVED)
            (increment-stat "proposals-approved")
            (increment-stat "proposals-rejected")
          )
          
          (ok new-status)
        )
      )
    )
  )
)

;; Execute approved proposal
(define-public (execute-proposal (proposal-id uint))
  (begin
    (asserts! (var-get governance-active) ERR_NOT_AUTHORIZED)
    (asserts! (or (is-owner) (is-authorized-executor)) ERR_OWNER_ONLY)
    
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
          (current-block (get-current-time))
          (execution-ready-block (+ (get end-block proposal-data) EXECUTION_DELAY)))
      
      ;; Validate execution conditions
      (asserts! (is-eq (get status proposal-data) PROPOSAL_STATUS_APPROVED) ERR_PROPOSAL_NOT_APPROVED)
      (asserts! (not (get executed proposal-data)) ERR_PROPOSAL_ALREADY_EXECUTED)
      (asserts! (>= current-block execution-ready-block) ERR_EXECUTION_DELAY_NOT_MET)
      
      ;; Mark as executed
      (map-set proposals proposal-id (merge proposal-data {
        status: PROPOSAL_STATUS_EXECUTED,
        executed: true,
        execution-block: current-block
      }))
      
      ;; Record execution details
      (map-set proposal-execution {proposal-id: proposal-id} {
        executed-by: tx-sender,
        execution-timestamp: current-block,
        transaction-hash: none
      })
      
      ;; Update statistics
      (increment-stat "proposals-executed")
      
      ;; Emit event
      (print {event: "proposal-executed", proposal-id: proposal-id, executor: tx-sender, amount: (get amount proposal-data)})
      
      (ok (get amount proposal-data))
    )
  )
)

;; Admin functions
(define-public (pause-governance)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set governance-active false)
    (ok true)
  )
)

(define-public (resume-governance)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set governance-active true)
    (ok true)
  )
)

(define-public (cancel-proposal (proposal-id uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND)))
      (asserts! (not (get executed proposal-data)) ERR_PROPOSAL_ALREADY_EXECUTED)
      
      (map-set proposals proposal-id (merge proposal-data {
        status: PROPOSAL_STATUS_CANCELLED
      }))
      
      (increment-stat "proposals-cancelled")
      (ok true)
    )
  )
)

(define-public (set-proposal-limits (min-amount uint) (max-amount uint))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (> min-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> max-amount min-amount) ERR_INVALID_AMOUNT)
    
    (var-set min-proposal-amount min-amount)
    (var-set max-proposal-amount max-amount)
    (ok true)
  )
)

(define-public (add-authorized-executor (executor principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-set authorized-executors executor true)
    (ok true)
  )
)

(define-public (remove-authorized-executor (executor principal))
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (map-delete authorized-executors executor)
    (ok true)
  )
)

;; Initialize governance contract
(define-public (initialize-governance)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    
    ;; Initialize statistics
    (map-set governance-statistics "proposals-created" u0)
    (map-set governance-statistics "votes-cast" u0)
    (map-set governance-statistics "proposals-approved" u0)
    (map-set governance-statistics "proposals-rejected" u0)
    (map-set governance-statistics "proposals-executed" u0)
    (map-set governance-statistics "proposals-cancelled" u0)
    
    (ok true)
  )
)

;; title: parent-governance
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

