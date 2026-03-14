;; title: RoadmapDAO
;; version: 1.0.0
;; summary: Community-driven roadmap prioritization DAO
;; description: RoadmapDAO captures user feedback loops and translates
;;   community input into prioritized development sprints.

;; =========================================================================
;; Constants
;; =========================================================================

;; Contract deployer is the initial admin
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_VOTED (err u101))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u102))
(define-constant ERR_SPRINT_NOT_FOUND (err u103))
(define-constant ERR_INVALID_STATUS (err u104))
(define-constant ERR_SPRINT_LOCKED (err u105))
(define-constant ERR_PROPOSAL_NOT_APPROVED (err u106))
(define-constant ERR_ALREADY_MEMBER (err u107))
(define-constant ERR_NOT_MEMBER (err u108))
(define-constant ERR_INVALID_INPUT (err u109))
(define-constant ERR_SPRINT_FULL (err u110))

;; Proposal statuses
(define-constant STATUS_OPEN u0)
(define-constant STATUS_APPROVED u1)
(define-constant STATUS_REJECTED u2)
(define-constant STATUS_IN_SPRINT u3)
(define-constant STATUS_COMPLETED u4)

;; Sprint statuses
(define-constant SPRINT_PLANNING u0)
(define-constant SPRINT_ACTIVE u1)
(define-constant SPRINT_COMPLETED u2)

;; Governance thresholds
(define-constant APPROVAL_THRESHOLD u10)  ;; minimum net votes to auto-approve
(define-constant MAX_SPRINT_ITEMS u10)    ;; max proposals per sprint

;; =========================================================================
;; Data Variables
;; =========================================================================

(define-data-var proposal-count uint u0)
(define-data-var sprint-count uint u0)
(define-data-var member-count uint u0)
(define-data-var vote-quorum uint u5)     ;; minimum votes needed

;; =========================================================================
;; Data Maps
;; =========================================================================

;; DAO membership
(define-map members
  principal
  {
    joined-at: uint,
    reputation: uint
  }
)

;; Feedback proposals submitted by community
(define-map proposals
  uint  ;; proposal-id
  {
    creator: principal,
    title: (string-ascii 80),
    description: (string-ascii 256),
    category: (string-ascii 40),
    status: uint,
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    sprint-id: uint
  }
)

;; Track individual votes per proposal
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { vote: bool }  ;; true = for, false = against
)

;; Development sprints
(define-map sprints
  uint  ;; sprint-id
  {
    name: (string-ascii 80),
    status: uint,
    created-at: uint,
    started-at: uint,
    completed-at: uint,
    item-count: uint
  }
)

;; Link proposals to sprint slots
(define-map sprint-items
  { sprint-id: uint, index: uint }
  { proposal-id: uint }
)

;; =========================================================================
;; Private Functions
;; =========================================================================

(define-private (is-admin (caller principal))
  (is-eq caller CONTRACT_OWNER)
)

(define-private (is-member (who principal))
  (is-some (map-get? members who))
)

;; =========================================================================
;; Public Functions - Membership
;; =========================================================================

;; Any user can join the DAO
(define-public (join-dao)
  (begin
    (asserts! (not (is-member tx-sender)) ERR_ALREADY_MEMBER)
    (let ((new-count (+ (var-get member-count) u1)))
      (map-set members tx-sender
        {
          joined-at: stacks-block-height,
          reputation: u1
        }
      )
      (var-set member-count new-count)
      (ok new-count)
    )
  )
)

;; =========================================================================
;; Public Functions - Proposals (Feedback Loop)
;; =========================================================================

;; Submit a new feedback proposal
(define-public (submit-proposal
    (title (string-ascii 80))
    (description (string-ascii 256))
    (category (string-ascii 40))
  )
  (begin
    (asserts! (is-member tx-sender) ERR_NOT_MEMBER)
    (asserts! (> (len title) u0) ERR_INVALID_INPUT)
    (let
      (
        (new-id (+ (var-get proposal-count) u1))
      )
      (map-set proposals new-id
        {
          creator: tx-sender,
          title: title,
          description: description,
          category: category,
          status: STATUS_OPEN,
          votes-for: u0,
          votes-against: u0,
          created-at: stacks-block-height,
          sprint-id: u0
        }
      )
      (var-set proposal-count new-id)
      (ok new-id)
    )
  )
)

;; Vote on a proposal (true = upvote, false = downvote)
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (begin
    (asserts! (is-member tx-sender) ERR_NOT_MEMBER)
    (let
      (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (vote-key { proposal-id: proposal-id, voter: tx-sender })
      )
      ;; Must be in OPEN status
      (asserts! (is-eq (get status proposal) STATUS_OPEN) ERR_INVALID_STATUS)
      ;; No double-voting
      (asserts! (is-none (map-get? proposal-votes vote-key)) ERR_ALREADY_VOTED)

      ;; Record vote
      (map-set proposal-votes vote-key { vote: vote-for })

      ;; Update tallies
      (let
        (
          (new-for (if vote-for (+ (get votes-for proposal) u1) (get votes-for proposal)))
          (new-against (if vote-for (get votes-against proposal) (+ (get votes-against proposal) u1)))
        )
        (map-set proposals proposal-id
          (merge proposal { votes-for: new-for, votes-against: new-against })
        )

        ;; Auto-approve if net votes reach threshold and quorum met
        (let
          (
            (total-votes (+ new-for new-against))
            (net-votes (if (>= new-for new-against) (- new-for new-against) u0))
          )
          (if (and (>= total-votes (var-get vote-quorum))
                   (>= net-votes APPROVAL_THRESHOLD))
            (begin
              (map-set proposals proposal-id
                (merge proposal { votes-for: new-for, votes-against: new-against, status: STATUS_APPROVED })
              )
              (ok true)
            )
            (ok true)
          )
        )
      )
    )
  )
)

;; Admin can manually approve or reject a proposal
(define-public (set-proposal-status (proposal-id uint) (new-status uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (or (is-eq new-status STATUS_APPROVED) (is-eq new-status STATUS_REJECTED)) ERR_INVALID_STATUS)
    (let
      (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      )
      (asserts! (is-eq (get status proposal) STATUS_OPEN) ERR_INVALID_STATUS)
      (map-set proposals proposal-id (merge proposal { status: new-status }))
      (ok true)
    )
  )
)

;; =========================================================================
;; Public Functions - Sprints (Prioritized Development)
;; =========================================================================

;; Admin creates a new sprint
(define-public (create-sprint (name (string-ascii 80)))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    (let
      (
        (new-id (+ (var-get sprint-count) u1))
      )
      (map-set sprints new-id
        {
          name: name,
          status: SPRINT_PLANNING,
          created-at: stacks-block-height,
          started-at: u0,
          completed-at: u0,
          item-count: u0
        }
      )
      (var-set sprint-count new-id)
      (ok new-id)
    )
  )
)

;; Add an approved proposal to a sprint (prioritization step)
(define-public (add-to-sprint (sprint-id uint) (proposal-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (let
      (
        (sprint (unwrap! (map-get? sprints sprint-id) ERR_SPRINT_NOT_FOUND))
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (current-count (get item-count sprint))
      )
      ;; Sprint must be in PLANNING
      (asserts! (is-eq (get status sprint) SPRINT_PLANNING) ERR_SPRINT_LOCKED)
      ;; Proposal must be APPROVED
      (asserts! (is-eq (get status proposal) STATUS_APPROVED) ERR_PROPOSAL_NOT_APPROVED)
      ;; Sprint not full
      (asserts! (< current-count MAX_SPRINT_ITEMS) ERR_SPRINT_FULL)

      ;; Add item to sprint
      (map-set sprint-items
        { sprint-id: sprint-id, index: current-count }
        { proposal-id: proposal-id }
      )
      ;; Update sprint item count
      (map-set sprints sprint-id
        (merge sprint { item-count: (+ current-count u1) })
      )
      ;; Mark proposal as in-sprint
      (map-set proposals proposal-id
        (merge proposal { status: STATUS_IN_SPRINT, sprint-id: sprint-id })
      )
      (ok true)
    )
  )
)

;; Start a sprint
(define-public (start-sprint (sprint-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (let
      (
        (sprint (unwrap! (map-get? sprints sprint-id) ERR_SPRINT_NOT_FOUND))
      )
      (asserts! (is-eq (get status sprint) SPRINT_PLANNING) ERR_SPRINT_LOCKED)
      (map-set sprints sprint-id
        (merge sprint { status: SPRINT_ACTIVE, started-at: stacks-block-height })
      )
      (ok true)
    )
  )
)

;; Complete a sprint
(define-public (complete-sprint (sprint-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (let
      (
        (sprint (unwrap! (map-get? sprints sprint-id) ERR_SPRINT_NOT_FOUND))
      )
      (asserts! (is-eq (get status sprint) SPRINT_ACTIVE) ERR_INVALID_STATUS)
      (map-set sprints sprint-id
        (merge sprint { status: SPRINT_COMPLETED, completed-at: stacks-block-height })
      )
      (ok true)
    )
  )
)

;; Mark a proposal as completed (within an active sprint)
(define-public (complete-proposal (proposal-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (let
      (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      )
      (asserts! (is-eq (get status proposal) STATUS_IN_SPRINT) ERR_INVALID_STATUS)
      (map-set proposals proposal-id
        (merge proposal { status: STATUS_COMPLETED })
      )
      (ok true)
    )
  )
)

;; =========================================================================
;; Public Functions - Governance
;; =========================================================================

;; Admin can update the vote quorum
(define-public (set-vote-quorum (new-quorum uint))
  (begin
    (asserts! (is-admin tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (> new-quorum u0) ERR_INVALID_INPUT)
    (var-set vote-quorum new-quorum)
    (ok true)
  )
)

;; =========================================================================
;; Read-Only Functions
;; =========================================================================

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-sprint (sprint-id uint))
  (map-get? sprints sprint-id)
)

(define-read-only (get-sprint-item (sprint-id uint) (index uint))
  (map-get? sprint-items { sprint-id: sprint-id, index: index })
)

(define-read-only (get-member (who principal))
  (map-get? members who)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-proposal-count)
  (var-get proposal-count)
)

(define-read-only (get-sprint-count)
  (var-get sprint-count)
)

(define-read-only (get-member-count)
  (var-get member-count)
)

(define-read-only (get-vote-quorum)
  (var-get vote-quorum)
)
