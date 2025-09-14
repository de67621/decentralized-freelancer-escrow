;; Dispute Arbitration System
;; Facilitates conflict resolution through community-based arbitration

(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-DISPUTE-NOT-FOUND (err u404))
(define-constant ERR-INVALID-STATUS (err u400))
(define-constant ERR-ALREADY-VOTED (err u409))

(define-data-var dispute-counter uint u0)

;; Dispute data structure
(define-map disputes
    { dispute-id: uint }
    {
        plaintiff: principal,
        defendant: principal,
        amount: uint,
        status: uint, ;; 1=created, 2=voting, 3=resolved
        votes-for: uint,
        votes-against: uint,
        created-at: uint
    }
)

;; Voting records
(define-map votes
    { dispute-id: uint, voter: principal }
    { vote: bool, voted-at: uint }
)

;; Arbitrator registry
(define-map arbitrators
    { arbitrator: principal }
    { active: bool, reputation: uint }
)

;; Register as arbitrator
(define-public (register-arbitrator)
    (begin
        (map-set arbitrators { arbitrator: tx-sender }
            { active: true, reputation: u100 }
        )
        (ok true)
    )
)

;; File a dispute
(define-public (file-dispute (defendant principal) (amount uint))
    (let ((dispute-id (+ (var-get dispute-counter) u1)))
        (asserts! (> amount u0) ERR-INVALID-STATUS)
        (map-set disputes { dispute-id: dispute-id }
            {
                plaintiff: tx-sender,
                defendant: defendant,
                amount: amount,
                status: u1,
                votes-for: u0,
                votes-against: u0,
                created-at: block-height
            }
        )
        (var-set dispute-counter dispute-id)
        (ok dispute-id)
    )
)

;; Start voting on dispute
(define-public (start-voting (dispute-id uint))
    (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND)))
        (asserts! (is-eq (get status dispute) u1) ERR-INVALID-STATUS)
        (map-set disputes { dispute-id: dispute-id }
            (merge dispute { status: u2 })
        )
        (ok true)
    )
)

;; Vote on dispute
(define-public (cast-vote (dispute-id uint) (vote-for bool))
    (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
          (arbitrator (unwrap! (map-get? arbitrators { arbitrator: tx-sender }) ERR-NOT-AUTHORIZED)))
        (asserts! (is-eq (get status dispute) u2) ERR-INVALID-STATUS)
        (asserts! (get active arbitrator) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? votes { dispute-id: dispute-id, voter: tx-sender })) ERR-ALREADY-VOTED)
        
        (map-set votes { dispute-id: dispute-id, voter: tx-sender }
            { vote: vote-for, voted-at: block-height }
        )
        
        (if vote-for
            (map-set disputes { dispute-id: dispute-id }
                (merge dispute { votes-for: (+ (get votes-for dispute) u1) })
            )
            (map-set disputes { dispute-id: dispute-id }
                (merge dispute { votes-against: (+ (get votes-against dispute) u1) })
            )
        )
        (ok true)
    )
)

;; Resolve dispute based on votes
(define-public (resolve-dispute (dispute-id uint))
    (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND)))
        (asserts! (is-eq (get status dispute) u2) ERR-INVALID-STATUS)
        (asserts! (> (+ (get votes-for dispute) (get votes-against dispute)) u2) ERR-INVALID-STATUS)
        
        (map-set disputes { dispute-id: dispute-id }
            (merge dispute { status: u3 })
        )
        (ok (> (get votes-for dispute) (get votes-against dispute)))
    )
)

;; Read-only functions
(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-dispute-count)
    (var-get dispute-counter)
)

(define-read-only (is-arbitrator (user principal))
    (match (map-get? arbitrators { arbitrator: user })
        arbitrator (get active arbitrator)
        false
    )
)