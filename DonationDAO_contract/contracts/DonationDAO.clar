;; title: DonationDAO
;; version: 1.0.0
;; summary: Charitable donation voting protocol for community-driven cause allocation
;; description: Enables community members to donate, propose charitable causes, vote on
;;              fund allocation, and track impact through oracle integration

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; CONSTANTS
;; ============================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CAUSE-NOT-FOUND (err u101))
(define-constant ERR-CAUSE-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-VOTING-CLOSED (err u104))
(define-constant ERR-VOTING-ACTIVE (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-CAUSE-NOT-ACTIVE (err u108))
(define-constant ERR-CAUSE-NOT-APPROVED (err u109))
(define-constant ERR-INVALID-ORACLE (err u110))
(define-constant ERR-DISBURSEMENT-FAILED (err u111))
(define-constant ERR-NO-VOTING-POWER (err u112))

;; Voting parameters
(define-constant VOTING-PERIOD u1440) ;; ~10 days in blocks (assuming ~10 min blocks)
(define-constant MIN-VOTES-REQUIRED u3) ;; Minimum votes to approve a cause
(define-constant QUORUM-PERCENTAGE u10) ;; 10% of total donors must vote

;; Cause status constants
(define-constant STATUS-PROPOSED u0)
(define-constant STATUS-VOTING u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-FUNDED u4)
(define-constant STATUS-COMPLETED u5)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Total donations received
(define-data-var total-donations uint u0)

;; Available funds for allocation
(define-data-var available-funds uint u0)

;; Cause counter for unique IDs
(define-data-var cause-counter uint u0)

;; Total number of donors
(define-data-var total-donors uint u0)

;; Oracle address for impact verification
(define-data-var impact-oracle principal CONTRACT-OWNER)

;; ============================================
;; DATA MAPS
;; ============================================

;; Donor information
(define-map donors
    principal
    {
        total-donated: uint,
        voting-power: uint,
        donation-count: uint,
        last-donation-block: uint
    }
)

;; Charitable causes
(define-map causes
    uint
    {
        name: (string-ascii 64),
        description: (string-ascii 256),
        recipient: principal,
        requested-amount: uint,
        allocated-amount: uint,
        disbursed-amount: uint,
        proposer: principal,
        status: uint,
        votes-for: uint,
        votes-against: uint,
        voting-start-block: uint,
        voting-end-block: uint,
        impact-score: uint,
        created-at: uint
    }
)

;; Track votes per cause per voter
(define-map cause-votes
    { cause-id: uint, voter: principal }
    { voted: bool, vote-for: bool, vote-amount: uint }
)

;; Impact reports from oracle
(define-map impact-reports
    uint
    {
        cause-id: uint,
        impact-score: uint,
        beneficiaries-reached: uint,
        verified: bool,
        report-block: uint,
        report-hash: (buff 32)
    }
)

;; Allocation history
(define-map allocation-history
    { cause-id: uint, round: uint }
    {
        amount: uint,
        block-height: uint,
        tx-sender: principal
    }
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Donate STX to the DAO pool
(define-public (donate (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update donor record
        (let (
            (current-donor (default-to
                { total-donated: u0, voting-power: u0, donation-count: u0, last-donation-block: u0 }
                (map-get? donors tx-sender)
            ))
            (is-new-donor (is-eq (get donation-count current-donor) u0))
        )
            ;; Update donor info
            (map-set donors tx-sender {
                total-donated: (+ (get total-donated current-donor) amount),
                voting-power: (+ (get voting-power current-donor) amount),
                donation-count: (+ (get donation-count current-donor) u1),
                last-donation-block: stacks-block-height
            })

            ;; Update totals
            (var-set total-donations (+ (var-get total-donations) amount))
            (var-set available-funds (+ (var-get available-funds) amount))

            ;; Increment donor count if new
            (if is-new-donor
                (var-set total-donors (+ (var-get total-donors) u1))
                true
            )
        )

        (ok amount)
    )
)

;; Propose a new charitable cause
(define-public (propose-cause
    (name (string-ascii 64))
    (description (string-ascii 256))
    (recipient principal)
    (requested-amount uint)
)
    (let (
        (cause-id (+ (var-get cause-counter) u1))
        (donor-info (map-get? donors tx-sender))
    )
        ;; Must be a donor to propose
        (asserts! (is-some donor-info) ERR-NOT-AUTHORIZED)
        (asserts! (> requested-amount u0) ERR-INVALID-AMOUNT)

        ;; Create the cause
        (map-set causes cause-id {
            name: name,
            description: description,
            recipient: recipient,
            requested-amount: requested-amount,
            allocated-amount: u0,
            disbursed-amount: u0,
            proposer: tx-sender,
            status: STATUS-PROPOSED,
            votes-for: u0,
            votes-against: u0,
            voting-start-block: u0,
            voting-end-block: u0,
            impact-score: u0,
            created-at: stacks-block-height
        })

        (var-set cause-counter cause-id)
        (ok cause-id)
    )
)

;; Start voting period for a cause (owner only)
(define-public (start-voting (cause-id uint))
    (let (
        (cause (unwrap! (map-get? causes cause-id) ERR-CAUSE-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status cause) STATUS-PROPOSED) ERR-VOTING-ACTIVE)

        (map-set causes cause-id (merge cause {
            status: STATUS-VOTING,
            voting-start-block: stacks-block-height,
            voting-end-block: (+ stacks-block-height VOTING-PERIOD)
        }))

        (ok true)
    )
)

;; Vote on a cause
(define-public (vote (cause-id uint) (vote-for bool))
    (let (
        (cause (unwrap! (map-get? causes cause-id) ERR-CAUSE-NOT-FOUND))
        (donor-info (unwrap! (map-get? donors tx-sender) ERR-NO-VOTING-POWER))
        (voting-power (get voting-power donor-info))
        (existing-vote (map-get? cause-votes { cause-id: cause-id, voter: tx-sender }))
    )
        ;; Validations
        (asserts! (is-eq (get status cause) STATUS-VOTING) ERR-VOTING-CLOSED)
        (asserts! (<= stacks-block-height (get voting-end-block cause)) ERR-VOTING-CLOSED)
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        (asserts! (> voting-power u0) ERR-NO-VOTING-POWER)

        ;; Record vote
        (map-set cause-votes
            { cause-id: cause-id, voter: tx-sender }
            { voted: true, vote-for: vote-for, vote-amount: voting-power }
        )

        ;; Update cause vote counts
        (if vote-for
            (map-set causes cause-id (merge cause {
                votes-for: (+ (get votes-for cause) voting-power)
            }))
            (map-set causes cause-id (merge cause {
                votes-against: (+ (get votes-against cause) voting-power)
            }))
        )

        (ok true)
    )
)

;; Finalize voting and determine outcome
(define-public (finalize-voting (cause-id uint))
    (let (
        (cause (unwrap! (map-get? causes cause-id) ERR-CAUSE-NOT-FOUND))
        (total-votes (+ (get votes-for cause) (get votes-against cause)))
    )
        (asserts! (is-eq (get status cause) STATUS-VOTING) ERR-VOTING-CLOSED)
        (asserts! (>= stacks-block-height (get voting-end-block cause)) ERR-VOTING-ACTIVE)

        ;; Check if approved (more votes for than against and meets minimum)
        (if (and
                (> (get votes-for cause) (get votes-against cause))
                (>= total-votes MIN-VOTES-REQUIRED)
            )
            (map-set causes cause-id (merge cause { status: STATUS-APPROVED }))
            (map-set causes cause-id (merge cause { status: STATUS-REJECTED }))
        )

        (ok true)
    )
)

;; Allocate funds to an approved cause
(define-public (allocate-funds (cause-id uint) (amount uint))
    (let (
        (cause (unwrap! (map-get? causes cause-id) ERR-CAUSE-NOT-FOUND))
        (current-available (var-get available-funds))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status cause) STATUS-APPROVED) ERR-CAUSE-NOT-APPROVED)
        (asserts! (<= amount current-available) ERR-INSUFFICIENT-FUNDS)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Update cause allocation
        (map-set causes cause-id (merge cause {
            allocated-amount: (+ (get allocated-amount cause) amount),
            status: STATUS-FUNDED
        }))

        ;; Update available funds
        (var-set available-funds (- current-available amount))

        (ok true)
    )
)

;; Disburse funds to cause recipient
(define-public (disburse-funds (cause-id uint) (amount uint))
    (let (
        (cause (unwrap! (map-get? causes cause-id) ERR-CAUSE-NOT-FOUND))
        (allocated (get allocated-amount cause))
        (already-disbursed (get disbursed-amount cause))
        (remaining (- allocated already-disbursed))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status cause) STATUS-FUNDED) ERR-CAUSE-NOT-APPROVED)
        (asserts! (<= amount remaining) ERR-INSUFFICIENT-FUNDS)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer to recipient
        (try! (as-contract (stx-transfer? amount tx-sender (get recipient cause))))

        ;; Update disbursed amount
        (map-set causes cause-id (merge cause {
            disbursed-amount: (+ already-disbursed amount)
        }))

        (ok true)
    )
)

;; Submit impact report (oracle only)
(define-public (submit-impact-report
    (cause-id uint)
    (impact-score uint)
    (beneficiaries-reached uint)
    (report-hash (buff 32))
)
    (let (
        (cause (unwrap! (map-get? causes cause-id) ERR-CAUSE-NOT-FOUND))
    )
        (asserts! (is-eq tx-sender (var-get impact-oracle)) ERR-INVALID-ORACLE)

        ;; Store impact report
        (map-set impact-reports cause-id {
            cause-id: cause-id,
            impact-score: impact-score,
            beneficiaries-reached: beneficiaries-reached,
            verified: true,
            report-block: stacks-block-height,
            report-hash: report-hash
        })

        ;; Update cause with impact score
        (map-set causes cause-id (merge cause {
            impact-score: impact-score,
            status: STATUS-COMPLETED
        }))

        (ok true)
    )
)

;; Update oracle address (owner only)
(define-public (set-impact-oracle (new-oracle principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set impact-oracle new-oracle)
        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get donor information
(define-read-only (get-donor-info (donor principal))
    (map-get? donors donor)
)

;; Get cause details
(define-read-only (get-cause (cause-id uint))
    (map-get? causes cause-id)
)

;; Get vote record
(define-read-only (get-vote (cause-id uint) (voter principal))
    (map-get? cause-votes { cause-id: cause-id, voter: voter })
)

;; Get impact report
(define-read-only (get-impact-report (cause-id uint))
    (map-get? impact-reports cause-id)
)

;; Get total donations
(define-read-only (get-total-donations)
    (var-get total-donations)
)

;; Get available funds
(define-read-only (get-available-funds)
    (var-get available-funds)
)

;; Get total donor count
(define-read-only (get-total-donors)
    (var-get total-donors)
)

;; Get cause count
(define-read-only (get-cause-count)
    (var-get cause-counter)
)

;; Get current oracle
(define-read-only (get-impact-oracle)
    (var-get impact-oracle)
)

;; Check if voting is active for a cause
(define-read-only (is-voting-active (cause-id uint))
    (let (
        (cause (map-get? causes cause-id))
    )
        (match cause
            cause-data (and
                (is-eq (get status cause-data) STATUS-VOTING)
                (<= stacks-block-height (get voting-end-block cause-data))
            )
            false
        )
    )
)

;; Get voting power of a donor
(define-read-only (get-voting-power (donor principal))
    (match (map-get? donors donor)
        donor-info (get voting-power donor-info)
        u0
    )
)

;; Check if address has voted on a cause
(define-read-only (has-voted (cause-id uint) (voter principal))
    (is-some (map-get? cause-votes { cause-id: cause-id, voter: voter }))
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Calculate percentage (helper)
(define-private (calculate-percentage (amount uint) (total uint))
    (if (is-eq total u0)
        u0
        (/ (* amount u100) total)
    )
)
