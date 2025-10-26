;; title: VoteVerse
;; version: 1.0.0
;; summary: A multi-level voting system for DAOs with weighted voting power
;; description: Allows weighted voting based on time-staked governance tokens and community reputation

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u101))
(define-constant ERR_PROPOSAL_EXPIRED (err u102))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u103))
(define-constant ERR_ALREADY_VOTED (err u104))
(define-constant ERR_INSUFFICIENT_STAKE (err u105))
(define-constant ERR_INVALID_PARAMETERS (err u106))
(define-constant ERR_STAKE_NOT_FOUND (err u107))
(define-constant ERR_STAKE_LOCKED (err u108))

;; Voting power multipliers (in basis points, 100 = 1x)
(define-constant BASE_VOTING_POWER u100)
(define-constant STAKE_MULTIPLIER_30_DAYS u120) ;; 1.2x
(define-constant STAKE_MULTIPLIER_90_DAYS u150) ;; 1.5x
(define-constant STAKE_MULTIPLIER_180_DAYS u200) ;; 2.0x
(define-constant STAKE_MULTIPLIER_365_DAYS u300) ;; 3.0x

;; Time periods in blocks (assuming ~10 min per block)
(define-constant BLOCKS_PER_DAY u144)
(define-constant PERIOD_30_DAYS (* BLOCKS_PER_DAY u30))
(define-constant PERIOD_90_DAYS (* BLOCKS_PER_DAY u90))
(define-constant PERIOD_180_DAYS (* BLOCKS_PER_DAY u180))
(define-constant PERIOD_365_DAYS (* BLOCKS_PER_DAY u365))

;; data vars
(define-data-var proposal-nonce uint u0)
(define-data-var min-stake-required uint u1000) ;; Minimum tokens to stake for voting
(define-data-var proposal-duration uint (* BLOCKS_PER_DAY u7)) ;; 7 days default

;; data maps

;; User stakes with lock period
(define-map user-stakes
    { user: principal }
    {
        amount: uint,
        stake-block: uint,
        lock-period: uint,
        reputation-score: uint
    }
)

;; Proposals
(define-map proposals
    { proposal-id: uint }
    {
        proposer: principal,
        title: (string-ascii 256),
        description: (string-ascii 1024),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        status: (string-ascii 20), ;; "active", "passed", "rejected", "expired"
        execution-delay: uint
    }
)

;; Track votes by user per proposal
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote-for: bool,
        voting-power: uint,
        block-height: uint
    }
)

;; Reputation tracking
(define-map user-reputation
    { user: principal }
    { score: uint, last-updated: uint }
)

;; private functions

;; Calculate time-based multiplier
(define-private (get-time-multiplier (lock-period uint))
    (if (>= lock-period PERIOD_365_DAYS)
        STAKE_MULTIPLIER_365_DAYS
        (if (>= lock-period PERIOD_180_DAYS)
            STAKE_MULTIPLIER_180_DAYS
            (if (>= lock-period PERIOD_90_DAYS)
                STAKE_MULTIPLIER_90_DAYS
                (if (>= lock-period PERIOD_30_DAYS)
                    STAKE_MULTIPLIER_30_DAYS
                    BASE_VOTING_POWER
                )
            )
        )
    )
)

;; Calculate reputation multiplier (score 0-100 maps to 1.0x-2.0x)
(define-private (get-reputation-multiplier (reputation uint))
    (+ u100 reputation)
)

;; Calculate total voting power
(define-private (calculate-voting-power (stake-amount uint) (time-multiplier uint) (reputation-multiplier uint))
    (/ (* (* stake-amount time-multiplier) reputation-multiplier) u10000)
)

;; read only functions

;; Get user stake information
(define-read-only (get-user-stake (user principal))
    (map-get? user-stakes { user: user })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get user vote on a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get user reputation
(define-read-only (get-reputation (user principal))
    (default-to
        { score: u0, last-updated: u0 }
        (map-get? user-reputation { user: user })
    )
)

;; Calculate current voting power for a user
(define-read-only (get-voting-power (user principal))
    (match (get-user-stake user)
        stake-info
        (let
            (
                (time-mult (get-time-multiplier (get lock-period stake-info)))
                (rep-info (get-reputation user))
                (rep-mult (get-reputation-multiplier (get score rep-info)))
            )
            (ok (calculate-voting-power (get amount stake-info) time-mult rep-mult))
        )
        (ok u0)
    )
)

;; Check if proposal is active
(define-read-only (is-proposal-active (proposal-id uint))
    (match (get-proposal proposal-id)
        proposal
        (and
            (is-eq (get status proposal) "active")
            (>= stacks-block-height (get start-block proposal))
            (<= stacks-block-height (get end-block proposal))
        )
        false
    )
)

;; Get current proposal nonce
(define-read-only (get-proposal-nonce)
    (ok (var-get proposal-nonce))
)

;; Get minimum stake required
(define-read-only (get-min-stake-required)
    (ok (var-get min-stake-required))
)

;; public functions

;; Stake tokens with lock period
(define-public (stake-tokens (amount uint) (lock-period uint))
    (let
        (
            (user tx-sender)
        )
        (asserts! (>= amount (var-get min-stake-required)) ERR_INSUFFICIENT_STAKE)
        (asserts! (or
            (is-eq lock-period PERIOD_30_DAYS)
            (is-eq lock-period PERIOD_90_DAYS)
            (is-eq lock-period PERIOD_180_DAYS)
            (is-eq lock-period PERIOD_365_DAYS)
        ) ERR_INVALID_PARAMETERS)

        ;; Store stake information
        (map-set user-stakes
            { user: user }
            {
                amount: amount,
                stake-block: stacks-block-height,
                lock-period: lock-period,
                reputation-score: u0
            }
        )

        ;; Initialize reputation if not exists
        (if (is-none (map-get? user-reputation { user: user }))
            (map-set user-reputation
                { user: user }
                { score: u0, last-updated: stacks-block-height }
            )
            true
        )

        (ok true)
    )
)

;; Unstake tokens (only after lock period)
(define-public (unstake-tokens)
    (let
        (
            (user tx-sender)
            (stake-info (unwrap! (get-user-stake user) ERR_STAKE_NOT_FOUND))
            (unlock-block (+ (get stake-block stake-info) (get lock-period stake-info)))
        )
        (asserts! (>= stacks-block-height unlock-block) ERR_STAKE_LOCKED)

        ;; Remove stake
        (map-delete user-stakes { user: user })

        (ok (get amount stake-info))
    )
)

;; Create a new proposal
(define-public (create-proposal (title (string-ascii 256)) (description (string-ascii 1024)) (execution-delay uint))
    (let
        (
            (proposer tx-sender)
            (new-proposal-id (+ (var-get proposal-nonce) u1))
            (current-block stacks-block-height)
            (end-block (+ current-block (var-get proposal-duration)))
            (stake-info (unwrap! (get-user-stake proposer) ERR_INSUFFICIENT_STAKE))
        )
        ;; Ensure proposer has staked tokens
        (asserts! (>= (get amount stake-info) (var-get min-stake-required)) ERR_INSUFFICIENT_STAKE)

        ;; Create proposal
        (map-set proposals
            { proposal-id: new-proposal-id }
            {
                proposer: proposer,
                title: title,
                description: description,
                start-block: current-block,
                end-block: end-block,
                votes-for: u0,
                votes-against: u0,
                status: "active",
                execution-delay: execution-delay
            }
        )

        ;; Increment nonce
        (var-set proposal-nonce new-proposal-id)

        (ok new-proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
    (let
        (
            (voter tx-sender)
            (proposal (unwrap! (get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
            (current-block stacks-block-height)
            (voting-power-result (unwrap! (get-voting-power voter) ERR_INSUFFICIENT_STAKE))
        )
        ;; Validate proposal is active
        (asserts! (is-proposal-active proposal-id) ERR_PROPOSAL_NOT_ACTIVE)

        ;; Check if already voted
        (asserts! (is-none (get-vote proposal-id voter)) ERR_ALREADY_VOTED)

        ;; Ensure user has voting power
        (asserts! (> voting-power-result u0) ERR_INSUFFICIENT_STAKE)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: voter }
            {
                vote-for: vote-for,
                voting-power: voting-power-result,
                block-height: current-block
            }
        )

        ;; Update proposal vote counts
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) voting-power-result)
                    (get votes-for proposal)
                ),
                votes-against: (if (not vote-for)
                    (+ (get votes-against proposal) voting-power-result)
                    (get votes-against proposal)
                )
            })
        )

        ;; Increase reputation for voting
        (let
            (
                (rep-info (get-reputation voter))
            )
            (map-set user-reputation
                { user: voter }
                {
                    score: (if (< (get score rep-info) u100)
                        (+ (get score rep-info) u1)
                        u100
                    ),
                    last-updated: current-block
                }
            )
        )

        (ok voting-power-result)
    )
)

;; Finalize a proposal (can be called by anyone after voting period ends)
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
            (current-block stacks-block-height)
        )
        ;; Check if voting period has ended
        (asserts! (> current-block (get end-block proposal)) ERR_PROPOSAL_NOT_ACTIVE)
        (asserts! (is-eq (get status proposal) "active") ERR_PROPOSAL_NOT_ACTIVE)

        ;; Determine outcome
        (let
            (
                (new-status (if (> (get votes-for proposal) (get votes-against proposal))
                    "passed"
                    "rejected"
                ))
            )
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal { status: new-status })
            )

            (ok new-status)
        )
    )
)

;; Update user reputation (only contract owner for now)
(define-public (update-reputation (user principal) (new-score uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-score u100) ERR_INVALID_PARAMETERS)

        (map-set user-reputation
            { user: user }
            { score: new-score, last-updated: stacks-block-height }
        )

        (ok true)
    )
)

;; Update minimum stake requirement (only contract owner)
(define-public (set-min-stake (new-min uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set min-stake-required new-min)
        (ok true)
    )
)

;; Update proposal duration (only contract owner)
(define-public (set-proposal-duration (new-duration uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-duration u0) ERR_INVALID_PARAMETERS)
        (var-set proposal-duration new-duration)
        (ok true)
    )
)
