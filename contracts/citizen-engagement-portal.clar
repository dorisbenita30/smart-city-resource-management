;; title: citizen-engagement-portal
;; version: 1.0.0
;; summary: Citizen Engagement Portal for Democratic Smart City Governance
;; description: Facilitates citizen participation in city governance through voting,
;;              feedback mechanisms, service requests, community funding, and
;;              transparent complaint resolution with civic reward incentives.

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-PROPOSAL (err u402))
(define-constant ERR-PROPOSAL-EXISTS (err u403))
(define-constant ERR-VOTING-CLOSED (err u404))
(define-constant ERR-ALREADY-VOTED (err u405))
(define-constant ERR-INSUFFICIENT-DEPOSIT (err u406))
(define-constant ERR-INVALID-REQUEST (err u407))
(define-constant ERR-REQUEST-CLOSED (err u408))
(define-constant ERR-INSUFFICIENT-FUNDS (err u409))
(define-constant ERR-INVALID-COMPLAINT (err u410))
(define-constant ERR-COMPLAINT-RESOLVED (err u411))
(define-constant ERR-INSUFFICIENT-REWARDS (err u412))

;; System constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-VOTING-PERIOD u2016) ;; ~2 weeks in blocks
(define-constant PROPOSAL-DEPOSIT u1000000) ;; 1 STX in microSTX
(define-constant MIN-QUORUM-PERCENTAGE u20) ;; 20% participation required
(define-constant CIVIC-REWARD-RATE u100) ;; Base reward for participation
(define-constant MAX-PROPOSALS u10000)
(define-constant MAX-SERVICE-REQUESTS u50000)
(define-constant MAX-COMPLAINTS u25000)

;; Proposal status constants
(define-constant PROPOSAL-ACTIVE u1)
(define-constant PROPOSAL-PASSED u2)
(define-constant PROPOSAL-REJECTED u3)
(define-constant PROPOSAL-EXPIRED u4)

;; Service request types
(define-constant SERVICE-INFRASTRUCTURE u1)
(define-constant SERVICE-UTILITIES u2)
(define-constant SERVICE-TRANSPORTATION u3)
(define-constant SERVICE-HEALTH u4)
(define-constant SERVICE-EDUCATION u5)

;; Complaint priorities
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; ========================================
;; DATA VARIABLES
;; ========================================

(define-data-var total-proposals uint u0)
(define-data-var total-service-requests uint u0)
(define-data-var total-complaints uint u0)
(define-data-var total-registered-citizens uint u0)
(define-data-var community-fund-balance uint u0)
(define-data-var total-civic-rewards-issued uint u0)

;; ========================================
;; DATA MAPS
;; ========================================

;; Citizen Registry
(define-map citizens
  { citizen-id: principal }
  {
    registration-date: uint,
    voting-power: uint,
    civic-score: uint,
    total-votes: uint,
    total-proposals: uint,
    reward-points: uint,
    reputation-level: uint
  }
)

;; Governance Proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: uint,
    voting-start: uint,
    voting-end: uint,
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    status: uint,
    execution-block: uint,
    deposit-amount: uint
  }
)

;; Individual Vote Records
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote-choice: bool, ;; true = for, false = against
    voting-power: uint,
    timestamp: uint
  }
)

;; Service Request System
(define-map service-requests
  { request-id: uint }
  {
    requester: principal,
    service-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    priority-level: uint,
    assigned-department: (string-ascii 50),
    status: uint,
    created-at: uint,
    resolved-at: uint,
    resolution-notes: (string-ascii 300)
  }
)

;; Community Project Funding
(define-map community-projects
  { project-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    current-funding: uint,
    contributor-count: uint,
    funding-deadline: uint,
    execution-start: uint,
    project-status: uint
  }
)

;; Project Funding Contributions
(define-map project-contributions
  { project-id: uint, contributor: principal }
  {
    amount-contributed: uint,
    contribution-date: uint,
    reward-points-earned: uint
  }
)

;; Complaint Management System
(define-map complaints
  { complaint-id: uint }
  {
    complainant: principal,
    subject: (string-ascii 100),
    description: (string-ascii 500),
    category: uint,
    priority: uint,
    assigned-officer: (string-ascii 50),
    status: uint,
    filed-at: uint,
    resolved-at: uint,
    resolution-summary: (string-ascii 300)
  }
)

;; Civic Reward Ledger
(define-map civic-rewards
  { citizen: principal }
  {
    total-earned: uint,
    total-redeemed: uint,
    current-balance: uint,
    last-activity: uint,
    reward-tier: uint
  }
)

;; Department Response Tracking
(define-map department-performance
  { department: (string-ascii 50) }
  {
    total-requests: uint,
    resolved-requests: uint,
    average-response-time: uint,
    citizen-satisfaction: uint,
    efficiency-rating: uint
  }
)

;; ========================================
;; AUTHORIZATION FUNCTIONS
;; ========================================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-registered-citizen (citizen principal))
  (is-some (map-get? citizens {citizen-id: citizen}))
)

(define-private (get-citizen-voting-power (citizen principal))
  (default-to u1 
    (get voting-power 
      (map-get? citizens {citizen-id: citizen})
    )
  )
)

;; ========================================
;; CITIZEN REGISTRATION
;; ========================================

(define-public (register-citizen)
  (begin
    (asserts! (is-none (map-get? citizens {citizen-id: tx-sender})) ERR-UNAUTHORIZED)
    
    (map-set citizens
      {citizen-id: tx-sender}
      {
        registration-date: block-height,
        voting-power: u1,
        civic-score: u0,
        total-votes: u0,
        total-proposals: u0,
        reward-points: u0,
        reputation-level: u1
      }
    )
    
    (map-set civic-rewards
      {citizen: tx-sender}
      {
        total-earned: u0,
        total-redeemed: u0,
        current-balance: u0,
        last-activity: block-height,
        reward-tier: u1
      }
    )
    
    (var-set total-registered-citizens (+ (var-get total-registered-citizens) u1))
    (ok "Registration successful")
  )
)

;; ========================================
;; PROPOSAL AND VOTING SYSTEM
;; ========================================

(define-public (create-proposal
  (title (string-ascii 100))
  (description (string-ascii 500))
  (proposal-type uint)
  (voting-duration uint))
  (let ((proposal-id (+ (var-get total-proposals) u1))
        (citizen-data (unwrap! (map-get? citizens {citizen-id: tx-sender}) ERR-UNAUTHORIZED)))
    (begin
      (asserts! (>= voting-duration MIN-VOTING-PERIOD) ERR-INVALID-PROPOSAL)
      (asserts! (< (var-get total-proposals) MAX-PROPOSALS) ERR-INVALID-PROPOSAL)
      
      ;; Create the proposal
      (map-set proposals
        {proposal-id: proposal-id}
        {
          proposer: tx-sender,
          title: title,
          description: description,
          proposal-type: proposal-type,
          voting-start: block-height,
          voting-end: (+ block-height voting-duration),
          votes-for: u0,
          votes-against: u0,
          total-votes: u0,
          status: PROPOSAL-ACTIVE,
          execution-block: u0,
          deposit-amount: PROPOSAL-DEPOSIT
        }
      )
      
      ;; Update citizen stats
      (map-set citizens
        {citizen-id: tx-sender}
        (merge citizen-data 
          {
            total-proposals: (+ (get total-proposals citizen-data) u1),
            civic-score: (+ (get civic-score citizen-data) u10)
          }
        )
      )
      
      ;; Award civic rewards for proposal creation
      (unwrap-panic (award-civic-rewards tx-sender (* CIVIC-REWARD-RATE u3)))
      
      (var-set total-proposals proposal-id)
      (ok proposal-id)
    )
  )
)

(define-public (vote-on-proposal 
  (proposal-id uint)
  (vote-for bool))
  (let ((proposal (unwrap! (map-get? proposals {proposal-id: proposal-id}) ERR-INVALID-PROPOSAL))
        (citizen-data (unwrap! (map-get? citizens {citizen-id: tx-sender}) ERR-UNAUTHORIZED))
        (voting-power (get-citizen-voting-power tx-sender)))
    (begin
      (asserts! (is-eq (get status proposal) PROPOSAL-ACTIVE) ERR-VOTING-CLOSED)
      (asserts! (<= block-height (get voting-end proposal)) ERR-VOTING-CLOSED)
      (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)
      
      ;; Record the vote
      (map-set votes
        {proposal-id: proposal-id, voter: tx-sender}
        {
          vote-choice: vote-for,
          voting-power: voting-power,
          timestamp: block-height
        }
      )
      
      ;; Update proposal vote counts
      (let ((new-votes-for (if vote-for 
                             (+ (get votes-for proposal) voting-power)
                             (get votes-for proposal)))
            (new-votes-against (if vote-for
                                 (get votes-against proposal)
                                 (+ (get votes-against proposal) voting-power))))
        
        (map-set proposals
          {proposal-id: proposal-id}
          (merge proposal 
            {
              votes-for: new-votes-for,
              votes-against: new-votes-against,
              total-votes: (+ (get total-votes proposal) voting-power)
            }
          )
        )
      )
      
      ;; Update citizen voting stats
      (map-set citizens
        {citizen-id: tx-sender}
        (merge citizen-data
          {
            total-votes: (+ (get total-votes citizen-data) u1),
            civic-score: (+ (get civic-score citizen-data) u5)
          }
        )
      )
      
      ;; Award civic rewards for voting
      (unwrap-panic (award-civic-rewards tx-sender CIVIC-REWARD-RATE))
      
      (ok "Vote recorded successfully")
    )
  )
)

;; ========================================
;; SERVICE REQUEST SYSTEM
;; ========================================

(define-public (submit-service-request
  (service-type uint)
  (title (string-ascii 100))
  (description (string-ascii 500))
  (priority uint))
  (let ((request-id (+ (var-get total-service-requests) u1)))
    (begin
      (asserts! (is-registered-citizen tx-sender) ERR-UNAUTHORIZED)
      (asserts! (< (var-get total-service-requests) MAX-SERVICE-REQUESTS) ERR-INVALID-REQUEST)
      (asserts! (<= priority PRIORITY-CRITICAL) ERR-INVALID-REQUEST)
      
      (map-set service-requests
        {request-id: request-id}
        {
          requester: tx-sender,
          service-type: service-type,
          title: title,
          description: description,
          priority-level: priority,
          assigned-department: "",
          status: u1, ;; Open status
          created-at: block-height,
          resolved-at: u0,
          resolution-notes: ""
        }
      )
      
      ;; Award civic rewards for service request
      (unwrap-panic (award-civic-rewards tx-sender (/ CIVIC-REWARD-RATE u2)))
      
      (var-set total-service-requests request-id)
      (ok request-id)
    )
  )
)

(define-public (assign-service-request
  (request-id uint)
  (department (string-ascii 50)))
  (let ((request (unwrap! (map-get? service-requests {request-id: request-id}) ERR-INVALID-REQUEST)))
    (begin
      (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status request) u1) ERR-REQUEST-CLOSED)
      
      (map-set service-requests
        {request-id: request-id}
        (merge request 
          {
            assigned-department: department,
            status: u2 ;; Assigned status
          }
        )
      )
      
      ;; Update department statistics
      (update-department-stats department)
      
      (ok "Request assigned successfully")
    )
  )
)

;; ========================================
;; COMMUNITY PROJECT FUNDING
;; ========================================

(define-public (create-community-project
  (title (string-ascii 100))
  (description (string-ascii 500))
  (funding-goal uint)
  (funding-duration uint))
  (let ((project-id (+ (var-get total-proposals) u1)))
    (begin
      (asserts! (is-registered-citizen tx-sender) ERR-UNAUTHORIZED)
      (asserts! (> funding-goal u0) ERR-INSUFFICIENT-FUNDS)
      
      (map-set community-projects
        {project-id: project-id}
        {
          creator: tx-sender,
          title: title,
          description: description,
          funding-goal: funding-goal,
          current-funding: u0,
          contributor-count: u0,
          funding-deadline: (+ block-height funding-duration),
          execution-start: u0,
          project-status: u1 ;; Funding phase
        }
      )
      
      ;; Award civic rewards for project creation
      (unwrap-panic (award-civic-rewards tx-sender (* CIVIC-REWARD-RATE u2)))
      
      (ok project-id)
    )
  )
)

(define-public (fund-community-project
  (project-id uint)
  (amount uint))
  (let ((project (unwrap! (map-get? community-projects {project-id: project-id}) ERR-INVALID-PROPOSAL)))
    (begin
      (asserts! (is-registered-citizen tx-sender) ERR-UNAUTHORIZED)
      (asserts! (> amount u0) ERR-INSUFFICIENT-FUNDS)
      (asserts! (<= block-height (get funding-deadline project)) ERR-VOTING-CLOSED)
      (asserts! (is-eq (get project-status project) u1) ERR-REQUEST-CLOSED)
      
      ;; Record contribution
      (map-set project-contributions
        {project-id: project-id, contributor: tx-sender}
        {
          amount-contributed: amount,
          contribution-date: block-height,
          reward-points-earned: (/ amount u1000) ;; 1 point per 1000 microSTX
        }
      )
      
      ;; Update project funding
      (map-set community-projects
        {project-id: project-id}
        (merge project
          {
            current-funding: (+ (get current-funding project) amount),
            contributor-count: (+ (get contributor-count project) u1)
          }
        )
      )
      
      ;; Award civic rewards for contribution
      (unwrap-panic (award-civic-rewards tx-sender (/ amount u1000)))
      
      (var-set community-fund-balance (+ (var-get community-fund-balance) amount))
      (ok "Contribution recorded successfully")
    )
  )
)

;; ========================================
;; COMPLAINT MANAGEMENT
;; ========================================

(define-public (file-complaint
  (subject (string-ascii 100))
  (description (string-ascii 500))
  (category uint)
  (priority uint))
  (let ((complaint-id (+ (var-get total-complaints) u1)))
    (begin
      (asserts! (is-registered-citizen tx-sender) ERR-UNAUTHORIZED)
      (asserts! (< (var-get total-complaints) MAX-COMPLAINTS) ERR-INVALID-COMPLAINT)
      (asserts! (<= priority PRIORITY-CRITICAL) ERR-INVALID-COMPLAINT)
      
      (map-set complaints
        {complaint-id: complaint-id}
        {
          complainant: tx-sender,
          subject: subject,
          description: description,
          category: category,
          priority: priority,
          assigned-officer: "",
          status: u1, ;; Filed status
          filed-at: block-height,
          resolved-at: u0,
          resolution-summary: ""
        }
      )
      
      ;; Award civic rewards for filing complaint
      (unwrap-panic (award-civic-rewards tx-sender (/ CIVIC-REWARD-RATE u2)))
      
      (var-set total-complaints complaint-id)
      (ok complaint-id)
    )
  )
)

(define-public (resolve-complaint
  (complaint-id uint)
  (resolution (string-ascii 300)))
  (let ((complaint (unwrap! (map-get? complaints {complaint-id: complaint-id}) ERR-INVALID-COMPLAINT)))
    (begin
      (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
      (asserts! (not (is-eq (get status complaint) u3)) ERR-COMPLAINT-RESOLVED) ;; Not already resolved
      
      (map-set complaints
        {complaint-id: complaint-id}
        (merge complaint
          {
            status: u3, ;; Resolved status
            resolved-at: block-height,
            resolution-summary: resolution
          }
        )
      )
      
      ;; Award complainant for successful resolution
      (unwrap-panic (award-civic-rewards (get complainant complaint) CIVIC-REWARD-RATE))
      
      (ok "Complaint resolved successfully")
    )
  )
)

;; ========================================
;; CIVIC REWARD SYSTEM
;; ========================================

(define-private (award-civic-rewards (citizen principal) (points uint))
  (let ((current-rewards (default-to
    {total-earned: u0, total-redeemed: u0, current-balance: u0, last-activity: u0, reward-tier: u1}
    (map-get? civic-rewards {citizen: citizen}))))
    (begin
      (map-set civic-rewards
        {citizen: citizen}
        {
          total-earned: (+ (get total-earned current-rewards) points),
          total-redeemed: (get total-redeemed current-rewards),
          current-balance: (+ (get current-balance current-rewards) points),
          last-activity: block-height,
          reward-tier: (calculate-reward-tier (+ (get total-earned current-rewards) points))
        }
      )
      
      (var-set total-civic-rewards-issued (+ (var-get total-civic-rewards-issued) points))
      (ok points)
    )
  )
)

(define-public (claim-civic-rewards (points uint))
  (let ((rewards (unwrap! (map-get? civic-rewards {citizen: tx-sender}) ERR-INSUFFICIENT-REWARDS)))
    (begin
      (asserts! (<= points (get current-balance rewards)) ERR-INSUFFICIENT-REWARDS)
      
      (map-set civic-rewards
        {citizen: tx-sender}
        (merge rewards
          {
            total-redeemed: (+ (get total-redeemed rewards) points),
            current-balance: (- (get current-balance rewards) points),
            last-activity: block-height
          }
        )
      )
      
      (ok "Rewards claimed successfully")
    )
  )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

(define-read-only (get-proposal-info (proposal-id uint))
  (map-get? proposals {proposal-id: proposal-id})
)

(define-read-only (get-citizen-profile (citizen principal))
  (map-get? citizens {citizen-id: citizen})
)

(define-read-only (get-service-request (request-id uint))
  (map-get? service-requests {request-id: request-id})
)

(define-read-only (get-community-project (project-id uint))
  (map-get? community-projects {project-id: project-id})
)

(define-read-only (get-complaint-details (complaint-id uint))
  (map-get? complaints {complaint-id: complaint-id})
)

(define-read-only (get-civic-rewards-balance (citizen principal))
  (map-get? civic-rewards {citizen: citizen})
)

(define-read-only (get-system-stats)
  {
    total-proposals: (var-get total-proposals),
    total-service-requests: (var-get total-service-requests),
    total-complaints: (var-get total-complaints),
    total-citizens: (var-get total-registered-citizens),
    community-fund: (var-get community-fund-balance),
    total-rewards-issued: (var-get total-civic-rewards-issued)
  }
)

;; ========================================
;; UTILITY FUNCTIONS
;; ========================================

(define-private (calculate-reward-tier (total-points uint))
  (if (>= total-points u10000)
    u5 ;; Platinum tier
    (if (>= total-points u5000)
      u4 ;; Gold tier
      (if (>= total-points u2000)
        u3 ;; Silver tier
        (if (>= total-points u500)
          u2 ;; Bronze tier
          u1 ;; Basic tier
        )
      )
    )
  )
)

(define-private (update-department-stats (department (string-ascii 50)))
  (let ((current-stats (default-to
    {total-requests: u0, resolved-requests: u0, average-response-time: u0,
     citizen-satisfaction: u0, efficiency-rating: u0}
    (map-get? department-performance {department: department}))))
    
    (map-set department-performance
      {department: department}
      (merge current-stats
        {
          total-requests: (+ (get total-requests current-stats) u1)
        }
      )
    )
  )
)
