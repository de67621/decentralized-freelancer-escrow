;; Project Escrow Manager
;; Handles secure fund escrow for freelance projects and manages milestone-based payment releases

(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-PROJECT-NOT-FOUND (err u404))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant ERR-INVALID-STATUS (err u400))
(define-constant CONTRACT-OWNER tx-sender)

(define-data-var project-counter uint u0)

;; Project data structure
(define-map projects
    { project-id: uint }
    {
        client: principal,
        freelancer: principal,
        amount: uint,
        status: uint, ;; 1=created, 2=funded, 3=completed
        created-at: uint
    }
)

;; Escrow balances
(define-map escrow-balances
    { project-id: uint }
    { balance: uint }
)

;; Create new project
(define-public (create-project (freelancer principal) (amount uint))
    (let ((project-id (+ (var-get project-counter) u1)))
        (asserts! (> amount u0) ERR-INSUFFICIENT-FUNDS)
        (map-set projects { project-id: project-id }
            {
                client: tx-sender,
                freelancer: freelancer,
                amount: amount,
                status: u1,
                created-at: block-height
            }
        )
        (var-set project-counter project-id)
        (ok project-id)
    )
)

;; Fund project
(define-public (fund-project (project-id uint))
    (let ((project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND)))
        (asserts! (is-eq (get client project) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status project) u1) ERR-INVALID-STATUS)
        (try! (stx-transfer? (get amount project) tx-sender (as-contract tx-sender)))
        (map-set projects { project-id: project-id }
            (merge project { status: u2 })
        )
        (map-set escrow-balances { project-id: project-id }
            { balance: (get amount project) }
        )
        (ok true)
    )
)

;; Complete project and release funds
(define-public (complete-project (project-id uint))
    (let ((project (unwrap! (map-get? projects { project-id: project-id }) ERR-PROJECT-NOT-FOUND))
          (escrow (unwrap! (map-get? escrow-balances { project-id: project-id }) ERR-PROJECT-NOT-FOUND)))
        (asserts! (is-eq (get client project) tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status project) u2) ERR-INVALID-STATUS)
        (try! (as-contract (stx-transfer? (get balance escrow) tx-sender (get freelancer project))))
        (map-set projects { project-id: project-id }
            (merge project { status: u3 })
        )
        (map-delete escrow-balances { project-id: project-id })
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

(define-read-only (get-project-count)
    (var-get project-counter)
)