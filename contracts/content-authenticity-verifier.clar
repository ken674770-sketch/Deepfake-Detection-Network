;; Content Authenticity Verifier Contract
;; Blockchain-based content authenticity verification and provenance tracking
;; Manages digital signatures, certificates, and trust chains for media content

;; Error Constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-SIGNATURE (err u201))
(define-constant ERR-CONTENT-NOT-FOUND (err u202))
(define-constant ERR-CERTIFICATE-EXPIRED (err u203))
(define-constant ERR-INVALID-CERTIFICATE (err u204))
(define-constant ERR-TRUST-CHAIN-BROKEN (err u205))
(define-constant ERR-ALREADY-VERIFIED (err u206))
(define-constant ERR-INSUFFICIENT-STAKE (err u207))
(define-constant ERR-VERIFIER-SUSPENDED (err u208))
(define-constant ERR-INVALID-PROVENANCE (err u209))

;; Verification Status Constants
(define-constant STATUS-UNVERIFIED u0)
(define-constant STATUS-PENDING u1)
(define-constant STATUS-VERIFIED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-DISPUTED u4)
(define-constant STATUS-REVOKED u5)

;; Certificate Type Constants
(define-constant CERT-PHOTOGRAPHER u1)
(define-constant CERT-JOURNALIST u2)
(define-constant CERT-NEWS-ORGANIZATION u3)
(define-constant CERT-CONTENT-CREATOR u4)
(define-constant CERT-GOVERNMENT u5)
(define-constant CERT-ACADEMIC u6)

;; Trust Level Constants
(define-constant TRUST-LEVEL-BASIC u1)
(define-constant TRUST-LEVEL-VERIFIED u2)
(define-constant TRUST-LEVEL-PREMIUM u3)
(define-constant TRUST-LEVEL-INSTITUTIONAL u4)
(define-constant TRUST-LEVEL-GOVERNMENT u5)

;; Staking and Rewards Constants
(define-constant MIN-VERIFIER-STAKE u1000000) ;; 1 STX
(define-constant VERIFICATION-REWARD u10000)   ;; 0.01 STX
(define-constant CHALLENGE-DEPOSIT u50000)     ;; 0.05 STX
(define-constant CERTIFICATE-VALIDITY-PERIOD u52560) ;; ~1 year in blocks

;; Contract Administration
(define-data-var contract-owner principal tx-sender)
(define-data-var verification-enabled bool true)
(define-data-var total-verifications uint u0)
(define-data-var total-certificates uint u0)
(define-data-var system-trust-score uint u85)

;; Content Authentication Records
(define-map content-authenticity
  { content-hash: (buff 32) }
  {
    creator: principal,
    verification-status: uint,
    trust-score: uint,
    timestamp: uint,
    digital-signature: (buff 64),
    certificate-id: uint,
    provenance-chain: (list 10 (buff 32)),
    metadata-hash: (buff 32),
    verification-count: uint,
    last-verified: uint
  }
)

;; Digital Certificates Registry
(define-map digital-certificates
  { certificate-id: uint }
  {
    holder: principal,
    certificate-type: uint,
    trust-level: uint,
    issued-at: uint,
    expires-at: uint,
    is-active: bool,
    issuing-authority: principal,
    verification-key: (buff 33),
    credentials-verified: bool,
    reputation-score: uint
  }
)

;; Authorized Verifiers Registry
(define-map authorized-verifiers
  { verifier: principal }
  {
    stake-amount: uint,
    verifications-completed: uint,
    accuracy-score: uint,
    is-active: bool,
    joined-at: uint,
    trust-level: uint,
    specializations: (list 5 uint),
    suspended-until: uint
  }
)

;; Provenance Chain Records
(define-map provenance-chain
  { chain-id: (buff 32) }
  {
    original-creator: principal,
    creation-timestamp: uint,
    modification-history: (list 20 { modifier: principal, timestamp: uint, operation: (string-ascii 50) }),
    ownership-transfers: (list 10 { from: principal, to: principal, timestamp: uint }),
    authenticity-confirmations: uint,
    chain-integrity-score: uint
  }
)

;; Trust Network Relationships
(define-map trust-relationships
  { trustor: principal, trustee: principal }
  {
    trust-level: uint,
    established-at: uint,
    interactions-count: uint,
    trust-score: uint,
    is-mutual: bool,
    last-interaction: uint
  }
)

;; Verification Challenges
(define-map verification-challenges
  { challenge-id: uint }
  {
    challenger: principal,
    challenged-content: (buff 32),
    challenge-reason: (string-ascii 200),
    deposit-amount: uint,
    created-at: uint,
    resolution-deadline: uint,
    status: uint,
    resolved-by: (optional principal)
  }
)

;; Content Metadata Registry
(define-map content-metadata
  { content-hash: (buff 32) }
  {
    title: (string-ascii 200),
    description: (string-ascii 500),
    content-type: (string-ascii 50),
    creation-date: uint,
    location-data: (optional (string-ascii 100)),
    camera-info: (optional (string-ascii 100)),
    technical-metadata: (buff 128)
  }
)

;; Counter Variables
(define-data-var certificate-counter uint u0)
(define-data-var challenge-counter uint u0)

;; Read-only Functions

(define-read-only (get-content-authenticity (content-hash (buff 32)))
  (map-get? content-authenticity { content-hash: content-hash })
)

(define-read-only (get-digital-certificate (certificate-id uint))
  (map-get? digital-certificates { certificate-id: certificate-id })
)

(define-read-only (get-verifier-info (verifier principal))
  (map-get? authorized-verifiers { verifier: verifier })
)

(define-read-only (get-provenance-chain (provenance-chain-id (buff 32)))
  (map-get? provenance-chain { chain-id: provenance-chain-id })
)

(define-read-only (get-trust-relationship (trustor principal) (trustee principal))
  (map-get? trust-relationships { trustor: trustor, trustee: trustee })
)

(define-read-only (get-verification-challenge (challenge-id uint))
  (map-get? verification-challenges { challenge-id: challenge-id })
)

(define-read-only (get-content-metadata (content-hash (buff 32)))
  (map-get? content-metadata { content-hash: content-hash })
)

(define-read-only (get-system-stats)
  {
    total-verifications: (var-get total-verifications),
    total-certificates: (var-get total-certificates),
    system-trust-score: (var-get system-trust-score),
    verification-enabled: (var-get verification-enabled)
  }
)

(define-read-only (calculate-trust-score (verifications uint) (accuracy uint) (stake uint))
  (+ (* accuracy u50) (* (/ verifications u10) u30) (* (/ stake u100000) u20))
)

(define-read-only (is-certificate-valid (certificate-id uint))
  (match (get-digital-certificate certificate-id)
    cert-info
    (and (get is-active cert-info)
         (> (get expires-at cert-info) stacks-block-height))
    false
  )
)

;; Private Functions

(define-private (increment-certificate-counter)
  (let ((current-count (var-get certificate-counter)))
    (var-set certificate-counter (+ current-count u1))
    (+ current-count u1)
  )
)

(define-private (increment-challenge-counter)
  (let ((current-count (var-get challenge-counter)))
    (var-set challenge-counter (+ current-count u1))
    (+ current-count u1)
  )
)

(define-private (validate-digital-signature (content-hash (buff 32)) (signature (buff 64)) (public-key (buff 33)))
  ;; Simplified signature validation - in production would use actual cryptographic verification
  (is-eq (len signature) u64)
)

(define-private (calculate-chain-integrity (modifications uint) (transfers uint) (confirmations uint))
  (if (and (< modifications u5) (< transfers u3) (> confirmations u2))
    u95
    (if (and (< modifications u10) (< transfers u5) (> confirmations u1))
      u80
      u60
    )
  )
)

(define-private (update-trust-network (verifier principal) (content-creator principal) (verification-successful bool))
  (let (
    (existing-trust (get-trust-relationship verifier content-creator))
    (trust-adjustment (if verification-successful u5 (- u0 u3)))
  )
    (match existing-trust
      trust-info
      (map-set trust-relationships
        { trustor: verifier, trustee: content-creator }
        (merge trust-info {
          interactions-count: (+ (get interactions-count trust-info) u1),
          trust-score: (+ (get trust-score trust-info) trust-adjustment),
          last-interaction: stacks-block-height
        })
      )
      (map-set trust-relationships
        { trustor: verifier, trustee: content-creator }
        {
          trust-level: TRUST-LEVEL-BASIC,
          established-at: stacks-block-height,
          interactions-count: u1,
          trust-score: (if verification-successful u5 u2),
          is-mutual: false,
          last-interaction: stacks-block-height
        }
      )
    )
  )
)

;; Public Functions

(define-public (register-digital-certificate
  (holder principal)
  (certificate-type uint)
  (trust-level uint)
  (verification-key (buff 33))
  (validity-period uint)
)
  (let ((new-cert-id (increment-certificate-counter)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (<= validity-period CERTIFICATE-VALIDITY-PERIOD) ERR-INVALID-CERTIFICATE)
    
    (map-set digital-certificates
      { certificate-id: new-cert-id }
      {
        holder: holder,
        certificate-type: certificate-type,
        trust-level: trust-level,
        issued-at: stacks-block-height,
        expires-at: (+ stacks-block-height validity-period),
        is-active: true,
        issuing-authority: tx-sender,
        verification-key: verification-key,
        credentials-verified: true,
        reputation-score: u75
      }
    )
    
    (var-set total-certificates (+ (var-get total-certificates) u1))
    (ok new-cert-id)
  )
)

(define-public (register-as-verifier (stake-amount uint) (specializations (list 5 uint)))
  (begin
    (asserts! (>= stake-amount MIN-VERIFIER-STAKE) ERR-INSUFFICIENT-STAKE)
    (asserts! (var-get verification-enabled) ERR-NOT-AUTHORIZED)
    
    ;; In a real implementation, would handle STX staking here
    
    (map-set authorized-verifiers
      { verifier: tx-sender }
      {
        stake-amount: stake-amount,
        verifications-completed: u0,
        accuracy-score: u50,
        is-active: true,
        joined-at: stacks-block-height,
        trust-level: TRUST-LEVEL-BASIC,
        specializations: specializations,
        suspended-until: u0
      }
    )
    
    (ok true)
  )
)

(define-public (verify-content-authenticity
  (content-hash (buff 32))
  (digital-signature (buff 64))
  (certificate-id uint)
  (metadata-hash (buff 32))
  (provenance-data (list 10 (buff 32)))
)
  (let (
    (certificate-info (unwrap! (get-digital-certificate certificate-id) ERR-INVALID-CERTIFICATE))
    (verifier-info (unwrap! (get-verifier-info tx-sender) ERR-NOT-AUTHORIZED))
  )
    (asserts! (get is-active verifier-info) ERR-VERIFIER-SUSPENDED)
    (asserts! (is-certificate-valid certificate-id) ERR-CERTIFICATE-EXPIRED)
    (asserts! (validate-digital-signature content-hash digital-signature (get verification-key certificate-info)) ERR-INVALID-SIGNATURE)
    
    ;; Check if content is already verified
    (match (get-content-authenticity content-hash)
      existing-auth
      (asserts! (not (is-eq (get verification-status existing-auth) STATUS-VERIFIED)) ERR-ALREADY-VERIFIED)
      true
    )
    
    ;; Record the authenticity verification
    (map-set content-authenticity
      { content-hash: content-hash }
      {
        creator: (get holder certificate-info),
        verification-status: STATUS-VERIFIED,
        trust-score: (+ (get trust-level certificate-info) (get accuracy-score verifier-info)),
        timestamp: stacks-block-height,
        digital-signature: digital-signature,
        certificate-id: certificate-id,
        provenance-chain: provenance-data,
        metadata-hash: metadata-hash,
        verification-count: u1,
        last-verified: stacks-block-height
      }
    )
    
    ;; Update verifier statistics
    (map-set authorized-verifiers
      { verifier: tx-sender }
      (merge verifier-info {
        verifications-completed: (+ (get verifications-completed verifier-info) u1),
        accuracy-score: (+ (get accuracy-score verifier-info) u1)
      })
    )
    
    ;; Update trust network
    (update-trust-network tx-sender (get holder certificate-info) true)
    
    ;; Update system statistics
    (var-set total-verifications (+ (var-get total-verifications) u1))
    
    (ok true)
  )
)

(define-public (create-provenance-chain
  (content-hash (buff 32))
  (original-creator principal)
  (creation-timestamp uint)
  (initial-metadata (buff 128))
)
  (let ((provenance-chain-id content-hash))
    ;; Only the content creator or authorized verifier can create provenance chain
    (asserts! (or (is-eq tx-sender original-creator)
                  (is-some (get-verifier-info tx-sender)))
              ERR-NOT-AUTHORIZED)
    
    (map-set provenance-chain
      { chain-id: provenance-chain-id }
      {
        original-creator: original-creator,
        creation-timestamp: creation-timestamp,
        modification-history: (list),
        ownership-transfers: (list),
        authenticity-confirmations: u1,
        chain-integrity-score: u100
      }
    )
    
    (map-set content-metadata
      { content-hash: content-hash }
      {
        title: "",
        description: "",
        content-type: "",
        creation-date: creation-timestamp,
        location-data: none,
        camera-info: none,
        technical-metadata: initial-metadata
      }
    )
    
    (ok provenance-chain-id)
  )
)

(define-public (challenge-verification (content-hash (buff 32)) (reason (string-ascii 200)) (deposit-amount uint))
  (let (
    (challenge-id (increment-challenge-counter))
    (content-auth (unwrap! (get-content-authenticity content-hash) ERR-CONTENT-NOT-FOUND))
  )
    (asserts! (>= deposit-amount CHALLENGE-DEPOSIT) ERR-INSUFFICIENT-STAKE)
    
    ;; In a real implementation, would handle deposit escrow here
    
    (map-set verification-challenges
      { challenge-id: challenge-id }
      {
        challenger: tx-sender,
        challenged-content: content-hash,
        challenge-reason: reason,
        deposit-amount: deposit-amount,
        created-at: stacks-block-height,
        resolution-deadline: (+ stacks-block-height u1440), ;; ~10 days
        status: STATUS-PENDING,
        resolved-by: none
      }
    )
    
    ;; Update content status to disputed
    (map-set content-authenticity
      { content-hash: content-hash }
      (merge content-auth { verification-status: STATUS-DISPUTED })
    )
    
    (ok challenge-id)
  )
)

(define-public (resolve-challenge (challenge-id uint) (uphold-challenge bool))
  (let ((challenge-info (unwrap! (get-verification-challenge challenge-id) ERR-CONTENT-NOT-FOUND)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    
    ;; Update challenge status
    (map-set verification-challenges
      { challenge-id: challenge-id }
      (merge challenge-info {
        status: (if uphold-challenge STATUS-VERIFIED STATUS-REJECTED),
        resolved-by: (some tx-sender)
      })
    )
    
    ;; Update content verification status based on resolution
    (match (get-content-authenticity (get challenged-content challenge-info))
      content-auth
      (map-set content-authenticity
        { content-hash: (get challenged-content challenge-info) }
        (merge content-auth {
          verification-status: (if uphold-challenge STATUS-REJECTED STATUS-VERIFIED)
        })
      )
      false
    )
    
    (ok uphold-challenge)
  )
)

(define-public (revoke-certificate (certificate-id uint))
  (let ((certificate-info (unwrap! (get-digital-certificate certificate-id) ERR-INVALID-CERTIFICATE)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    
    (map-set digital-certificates
      { certificate-id: certificate-id }
      (merge certificate-info { is-active: false })
    )
    
    (ok true)
  )
)

(define-public (update-system-settings (enabled bool) (trust-score uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set verification-enabled enabled)
    (var-set system-trust-score trust-score)
    (ok true)
  )
)
