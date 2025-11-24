;; title: ServiceLink
;; version: 1.0.0
;; summary: Escrow contract for service providers
;; description: A generalized escrow contract securing tokenized payments with dispute resolution

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ESCROW-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-TRANSFER-FAILED (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-SELF-ESCROW (err u106))
(define-constant ERR-DISPUTE-EXISTS (err u107))
(define-constant ERR-NO-DISPUTE (err u108))

;; Escrow status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-REFUNDED u3)
(define-constant STATUS-DISPUTED u4)
(define-constant STATUS-RESOLVED u5)

;; data vars
(define-data-var escrow-nonce uint u0)
(define-data-var arbiter principal CONTRACT-OWNER)

;; data maps
(define-map escrows
    uint
    {
        client: principal,
        provider: principal,
        amount: uint,
        status: uint,
        description: (string-utf8 256),
        created-at: uint,
        completed-at: uint
    }
)

(define-map disputes
    uint
    {
        reason: (string-utf8 512),
        initiated-by: principal,
        created-at: uint,
        resolution: (string-utf8 512),
        client-vote: bool,
        provider-vote: bool
    }
)

;; public functions

;; Create a new escrow agreement
(define-public (create-escrow (provider principal) (amount uint) (description (string-utf8 256)))
    (let
        (
            (escrow-id (var-get escrow-nonce))
        )
        ;; Validate inputs
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq tx-sender provider)) ERR-SELF-ESCROW)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Create escrow record
        (map-set escrows escrow-id
            {
                client: tx-sender,
                provider: provider,
                amount: amount,
                status: STATUS-ACTIVE,
                description: description,
                created-at: stacks-block-height,
                completed-at: u0
            }
        )

        ;; Increment nonce
        (var-set escrow-nonce (+ escrow-id u1))

        (ok escrow-id)
    )
)

;; Client confirms service completion and releases funds to provider
(define-public (complete-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (provider (get provider escrow))
            (amount (get amount escrow))
            (status (get status escrow))
        )
        ;; Only client can complete
        (asserts! (is-eq tx-sender client) ERR-NOT-AUTHORIZED)
        ;; Must be active
        (asserts! (is-eq status STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Transfer funds to provider
        (try! (as-contract (stx-transfer? amount tx-sender provider)))

        ;; Update escrow status
        (map-set escrows escrow-id
            (merge escrow {
                status: STATUS-COMPLETED,
                completed-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Provider can request refund back to client (e.g., cannot fulfill service)
(define-public (refund-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (provider (get provider escrow))
            (amount (get amount escrow))
            (status (get status escrow))
        )
        ;; Only provider can initiate refund
        (asserts! (is-eq tx-sender provider) ERR-NOT-AUTHORIZED)
        ;; Must be active
        (asserts! (is-eq status STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Transfer funds back to client
        (try! (as-contract (stx-transfer? amount tx-sender client)))

        ;; Update escrow status
        (map-set escrows escrow-id
            (merge escrow {
                status: STATUS-REFUNDED,
                completed-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Initiate a dispute on an escrow
(define-public (initiate-dispute (escrow-id uint) (reason (string-utf8 512)))
    (let
        (
            (escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (provider (get provider escrow))
            (status (get status escrow))
        )
        ;; Only client or provider can dispute
        (asserts! (or (is-eq tx-sender client) (is-eq tx-sender provider)) ERR-NOT-AUTHORIZED)
        ;; Must be active
        (asserts! (is-eq status STATUS-ACTIVE) ERR-INVALID-STATUS)
        ;; No existing dispute
        (asserts! (is-none (map-get? disputes escrow-id)) ERR-DISPUTE-EXISTS)

        ;; Create dispute record
        (map-set disputes escrow-id
            {
                reason: reason,
                initiated-by: tx-sender,
                created-at: stacks-block-height,
                resolution: u"",
                client-vote: false,
                provider-vote: false
            }
        )

        ;; Update escrow status to disputed
        (map-set escrows escrow-id
            (merge escrow {
                status: STATUS-DISPUTED
            })
        )

        (ok true)
    )
)

;; Arbiter resolves dispute - can release to provider or refund to client
(define-public (resolve-dispute (escrow-id uint) (release-to-provider bool) (resolution (string-utf8 512)))
    (let
        (
            (escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
            (dispute (unwrap! (map-get? disputes escrow-id) ERR-NO-DISPUTE))
            (client (get client escrow))
            (provider (get provider escrow))
            (amount (get amount escrow))
            (status (get status escrow))
        )
        ;; Only arbiter can resolve
        (asserts! (is-eq tx-sender (var-get arbiter)) ERR-NOT-AUTHORIZED)
        ;; Must be disputed
        (asserts! (is-eq status STATUS-DISPUTED) ERR-INVALID-STATUS)

        ;; Transfer funds based on resolution
        (if release-to-provider
            (try! (as-contract (stx-transfer? amount tx-sender provider)))
            (try! (as-contract (stx-transfer? amount tx-sender client)))
        )

        ;; Update dispute with resolution
        (map-set disputes escrow-id
            (merge dispute {
                resolution: resolution
            })
        )

        ;; Update escrow status to resolved
        (map-set escrows escrow-id
            (merge escrow {
                status: STATUS-RESOLVED,
                completed-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Cancel escrow by mutual agreement (both parties must call)
(define-public (vote-cancel (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows escrow-id) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (provider (get provider escrow))
            (amount (get amount escrow))
            (status (get status escrow))
            (existing-dispute (default-to
                {
                    reason: u"Mutual cancellation",
                    initiated-by: tx-sender,
                    created-at: stacks-block-height,
                    resolution: u"",
                    client-vote: false,
                    provider-vote: false
                }
                (map-get? disputes escrow-id)
            ))
        )
        ;; Only client or provider can vote
        (asserts! (or (is-eq tx-sender client) (is-eq tx-sender provider)) ERR-NOT-AUTHORIZED)
        ;; Must be active
        (asserts! (is-eq status STATUS-ACTIVE) ERR-INVALID-STATUS)

        ;; Update vote based on caller
        (let
            (
                (updated-dispute
                    (if (is-eq tx-sender client)
                        (merge existing-dispute { client-vote: true })
                        (merge existing-dispute { provider-vote: true })
                    )
                )
                (client-voted (if (is-eq tx-sender client) true (get client-vote existing-dispute)))
                (provider-voted (if (is-eq tx-sender provider) true (get provider-vote existing-dispute)))
            )

            ;; Save updated dispute
            (map-set disputes escrow-id updated-dispute)

            ;; If both voted, process refund
            (if (and client-voted provider-voted)
                (begin
                    ;; Transfer funds back to client
                    (try! (as-contract (stx-transfer? amount tx-sender client)))

                    ;; Update escrow status
                    (map-set escrows escrow-id
                        (merge escrow {
                            status: STATUS-REFUNDED,
                            completed-at: stacks-block-height
                        })
                    )
                    (ok true)
                )
                (ok true)
            )
        )
    )
)

;; Update arbiter (only contract owner)
(define-public (set-arbiter (new-arbiter principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set arbiter new-arbiter)
        (ok true)
    )
)

;; read only functions

;; Get escrow details
(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows escrow-id)
)

;; Get dispute details
(define-read-only (get-dispute (escrow-id uint))
    (map-get? disputes escrow-id)
)

;; Get current escrow nonce
(define-read-only (get-escrow-count)
    (var-get escrow-nonce)
)

;; Get arbiter
(define-read-only (get-arbiter)
    (var-get arbiter)
)

;; Check if escrow is active
(define-read-only (is-escrow-active (escrow-id uint))
    (match (map-get? escrows escrow-id)
        escrow (is-eq (get status escrow) STATUS-ACTIVE)
        false
    )
)

;; Get escrow status as string
(define-read-only (get-escrow-status-name (escrow-id uint))
    (match (map-get? escrows escrow-id)
        escrow
            (let ((status (get status escrow)))
                (if (is-eq status STATUS-ACTIVE) (some "active")
                    (if (is-eq status STATUS-COMPLETED) (some "completed")
                        (if (is-eq status STATUS-REFUNDED) (some "refunded")
                            (if (is-eq status STATUS-DISPUTED) (some "disputed")
                                (if (is-eq status STATUS-RESOLVED) (some "resolved")
                                    none
                                )
                            )
                        )
                    )
                )
            )
        none
    )
)

;; private functions
;;
