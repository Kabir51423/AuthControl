;; CredGuard - Credential Management System
;; A decentralized credential verification solution built on Stacks blockchain

;; Constants
(define-constant SYSTEM_OPERATOR tx-sender)
(define-constant ERR_FORBIDDEN (err u300))
(define-constant ERR_CREDENTIAL_MISSING (err u301))
(define-constant ERR_CREDENTIAL_DUPLICATE (err u302))
(define-constant ERR_INVALID_DATA (err u303))
(define-constant ERR_PORTFOLIO_MISSING (err u304))
(define-constant ERR_PERMISSION_DENIED (err u305))
(define-constant ERR_PORTFOLIO_SEALED (err u306))
(define-constant ERR_INVALID_PROOF (err u307))

;; Data structures
(define-map portfolios 
    { portfolio-id: uint } 
    { 
        holder: principal,
        label: (string-ascii 64),
        initialized-at: uint,
        is-sealed: bool,
        verification-count: uint
    }
)

(define-map portfolio-credentials
    { portfolio-id: uint, credential-id: (string-ascii 32) }
    {
        credential-proof: (buff 32),
        notes: (string-ascii 256),
        issued-at: uint,
        last-verified: uint,
        clearance-level: uint
    }
)

(define-map portfolio-authorizations
    { portfolio-id: uint, verifier: principal }
    { 
        authorization-level: uint,
        approved-at: uint,
        approved-by: principal
    }
)

(define-map holder-portfolios
    { holder: principal }
    { portfolio-collection: (list 100 uint) }
)

;; Data variables
(define-data-var next-portfolio-id uint u1)
(define-data-var system-halted bool false)

;; Authorization levels
(define-constant LEVEL_OBSERVER u1)
(define-constant LEVEL_VALIDATOR u2)
(define-constant LEVEL_CONTROLLER u3)

;; Private functions
(define-private (is-system-operator)
    (is-eq tx-sender SYSTEM_OPERATOR)
)

(define-private (is-portfolio-holder (portfolio-id uint))
    (match (map-get? portfolios { portfolio-id: portfolio-id })
        portfolio-record (is-eq tx-sender (get holder portfolio-record))
        false
    )
)

(define-private (has-portfolio-authorization (portfolio-id uint) (verifier principal) (required-level uint))
    (or 
        (is-portfolio-holder portfolio-id)
        (match (map-get? portfolio-authorizations { portfolio-id: portfolio-id, verifier: verifier })
            auth-record (>= (get authorization-level auth-record) required-level)
            false
        )
    )
)

(define-private (is-portfolio-sealed (portfolio-id uint))
    (match (map-get? portfolios { portfolio-id: portfolio-id })
        portfolio-record (get is-sealed portfolio-record)
        true
    )
)

(define-private (increment-verification-count (portfolio-id uint))
    (match (map-get? portfolios { portfolio-id: portfolio-id })
        portfolio-record 
        (map-set portfolios 
            { portfolio-id: portfolio-id }
            (merge portfolio-record { verification-count: (+ (get verification-count portfolio-record) u1) })
        )
        false
    )
)

(define-private (add-portfolio-to-holder (holder principal) (portfolio-id uint))
    (let ((existing-collection (default-to { portfolio-collection: (list) } (map-get? holder-portfolios { holder: holder }))))
        (map-set holder-portfolios
            { holder: holder }
            { portfolio-collection: (unwrap-panic (as-max-len? (append (get portfolio-collection existing-collection) portfolio-id) u100)) }
        )
    )
)

;; Public functions

;; Initialize a new portfolio
(define-public (initialize-portfolio (label (string-ascii 64)))
    (let ((portfolio-id (var-get next-portfolio-id)))
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (> (len label) u0) ERR_INVALID_DATA)
        
        (map-set portfolios
            { portfolio-id: portfolio-id }
            {
                holder: tx-sender,
                label: label,
                initialized-at: block-height,
                is-sealed: false,
                verification-count: u0
            }
        )
        
        (add-portfolio-to-holder tx-sender portfolio-id)
        (var-set next-portfolio-id (+ portfolio-id u1))
        
        (ok portfolio-id)
    )
)

;; Issue a credential in a portfolio
(define-public (issue-credential 
    (portfolio-id uint) 
    (credential-id (string-ascii 32)) 
    (credential-proof (buff 32))
    (notes (string-ascii 256))
    (clearance-level uint)
)
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (has-portfolio-authorization portfolio-id tx-sender LEVEL_VALIDATOR) ERR_PERMISSION_DENIED)
        (asserts! (not (is-portfolio-sealed portfolio-id)) ERR_PORTFOLIO_SEALED)
        (asserts! (> (len credential-id) u0) ERR_INVALID_DATA)
        (asserts! (> (len credential-proof) u0) ERR_INVALID_PROOF)
        (asserts! (<= clearance-level u3) ERR_INVALID_DATA)
        
        (asserts! (is-none (map-get? portfolio-credentials { portfolio-id: portfolio-id, credential-id: credential-id })) ERR_CREDENTIAL_DUPLICATE)
        
        (map-set portfolio-credentials
            { portfolio-id: portfolio-id, credential-id: credential-id }
            {
                credential-proof: credential-proof,
                notes: notes,
                issued-at: block-height,
                last-verified: block-height,
                clearance-level: clearance-level
            }
        )
        
        (increment-verification-count portfolio-id)
        (ok true)
    )
)

;; Verify a credential from a portfolio
(define-public (verify-credential (portfolio-id uint) (credential-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (has-portfolio-authorization portfolio-id tx-sender LEVEL_OBSERVER) ERR_PERMISSION_DENIED)
        (asserts! (not (is-portfolio-sealed portfolio-id)) ERR_PORTFOLIO_SEALED)
        (asserts! (> (len credential-id) u0) ERR_INVALID_DATA)
        
        (match (map-get? portfolio-credentials { portfolio-id: portfolio-id, credential-id: credential-id })
            credential-record
            (begin
                (map-set portfolio-credentials
                    { portfolio-id: portfolio-id, credential-id: credential-id }
                    (merge credential-record { last-verified: block-height })
                )
                (increment-verification-count portfolio-id)
                (ok credential-record)
            )
            ERR_CREDENTIAL_MISSING
        )
    )
)

;; Update credential notes
(define-public (update-credential-notes 
    (portfolio-id uint) 
    (credential-id (string-ascii 32))
    (updated-notes (string-ascii 256))
)
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (has-portfolio-authorization portfolio-id tx-sender LEVEL_VALIDATOR) ERR_PERMISSION_DENIED)
        (asserts! (not (is-portfolio-sealed portfolio-id)) ERR_PORTFOLIO_SEALED)
        (asserts! (> (len credential-id) u0) ERR_INVALID_DATA)
        
        (match (map-get? portfolio-credentials { portfolio-id: portfolio-id, credential-id: credential-id })
            credential-record
            (begin
                (map-set portfolio-credentials
                    { portfolio-id: portfolio-id, credential-id: credential-id }
                    (merge credential-record { 
                        notes: updated-notes,
                        last-verified: block-height 
                    })
                )
                (ok true)
            )
            ERR_CREDENTIAL_MISSING
        )
    )
)

;; Revoke a credential from a portfolio
(define-public (revoke-credential (portfolio-id uint) (credential-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (has-portfolio-authorization portfolio-id tx-sender LEVEL_CONTROLLER) ERR_PERMISSION_DENIED)
        (asserts! (not (is-portfolio-sealed portfolio-id)) ERR_PORTFOLIO_SEALED)
        (asserts! (> (len credential-id) u0) ERR_INVALID_DATA)
        
        (asserts! (is-some (map-get? portfolio-credentials { portfolio-id: portfolio-id, credential-id: credential-id })) ERR_CREDENTIAL_MISSING)
        
        (map-delete portfolio-credentials { portfolio-id: portfolio-id, credential-id: credential-id })
        (ok true)
    )
)

;; Approve authorization to a portfolio
(define-public (approve-authorization 
    (portfolio-id uint) 
    (verifier principal) 
    (authorization-level uint)
)
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (is-portfolio-holder portfolio-id) ERR_PERMISSION_DENIED)
        (asserts! (<= authorization-level LEVEL_CONTROLLER) ERR_INVALID_DATA)
        (asserts! (not (is-eq verifier tx-sender)) ERR_INVALID_DATA)
        
        (map-set portfolio-authorizations
            { portfolio-id: portfolio-id, verifier: verifier }
            {
                authorization-level: authorization-level,
                approved-at: block-height,
                approved-by: tx-sender
            }
        )
        
        (add-portfolio-to-holder verifier portfolio-id)
        (ok true)
    )
)

;; Withdraw authorization from a portfolio
(define-public (withdraw-authorization (portfolio-id uint) (verifier principal))
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (is-portfolio-holder portfolio-id) ERR_PERMISSION_DENIED)
        
        (map-delete portfolio-authorizations { portfolio-id: portfolio-id, verifier: verifier })
        (ok true)
    )
)

;; Seal/unseal a portfolio
(define-public (set-portfolio-seal (portfolio-id uint) (sealed bool))
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (has-portfolio-authorization portfolio-id tx-sender LEVEL_CONTROLLER) ERR_PERMISSION_DENIED)
        
        (match (map-get? portfolios { portfolio-id: portfolio-id })
            portfolio-record
            (begin
                (map-set portfolios
                    { portfolio-id: portfolio-id }
                    (merge portfolio-record { is-sealed: sealed })
                )
                (ok true)
            )
            ERR_PORTFOLIO_MISSING
        )
    )
)

;; Transfer portfolio holdership
(define-public (transfer-holdership (portfolio-id uint) (new-holder principal))
    (begin
        (asserts! (not (var-get system-halted)) ERR_FORBIDDEN)
        (asserts! (is-portfolio-holder portfolio-id) ERR_PERMISSION_DENIED)
        (asserts! (not (is-eq new-holder tx-sender)) ERR_INVALID_DATA)
        
        (match (map-get? portfolios { portfolio-id: portfolio-id })
            portfolio-record
            (begin
                (map-set portfolios
                    { portfolio-id: portfolio-id }
                    (merge portfolio-record { holder: new-holder })
                )
                (add-portfolio-to-holder new-holder portfolio-id)
                (ok true)
            )
            ERR_PORTFOLIO_MISSING
        )
    )
)

;; Emergency halt (system operator only)
(define-public (emergency-halt (halted bool))
    (begin
        (asserts! (is-system-operator) ERR_FORBIDDEN)
        (var-set system-halted halted)
        (ok true)
    )
)

;; Read-only functions

;; Get portfolio information
(define-read-only (get-portfolio-info (portfolio-id uint))
    (map-get? portfolios { portfolio-id: portfolio-id })
)

;; Get portfolio authorization for a verifier
(define-read-only (get-portfolio-authorization (portfolio-id uint) (verifier principal))
    (map-get? portfolio-authorizations { portfolio-id: portfolio-id, verifier: verifier })
)

;; Get holder's portfolios
(define-read-only (get-holder-portfolios (holder principal))
    (map-get? holder-portfolios { holder: holder })
)

;; Check if credential exists
(define-read-only (credential-exists (portfolio-id uint) (credential-id (string-ascii 32)))
    (is-some (map-get? portfolio-credentials { portfolio-id: portfolio-id, credential-id: credential-id }))
)

;; Get next portfolio ID
(define-read-only (get-next-portfolio-id)
    (var-get next-portfolio-id)
)

;; Check if system is halted
(define-read-only (is-system-halted)
    (var-get system-halted)
)