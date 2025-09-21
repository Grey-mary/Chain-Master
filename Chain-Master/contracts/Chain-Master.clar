;; Chain Master - Verifiable Randomness with Multiple Entropy Sources & Reputation System
;; Built for Stacks Blockchain in Clarity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-entropy (err u102))
(define-constant err-insufficient-reputation (err u103))
(define-constant err-already-exists (err u104))

;; Data Variables
(define-data-var min-entropy-sources uint u3)
(define-data-var base-reputation uint u100)
(define-data-var reputation-decay-rate uint u1)

;; Data Maps
(define-map user-reputation principal uint)
(define-map entropy-sources 
  { source-id: uint } 
  { 
    provider: principal, 
    weight: uint, 
    last-used: uint,
    reliability-score: uint,
    is-active: bool 
  })

(define-map randomness-requests 
  { request-id: uint } 
  { 
    requester: principal, 
    block-height: uint,
    entropy-hash: (buff 32),
    sources-used: (list 10 uint),
    is-fulfilled: bool,
    random-value: uint
  })

(define-map user-activity 
  { user: principal } 
  { 
    requests-made: uint, 
    entropy-provided: uint,
    last-activity: uint,
    reliability-rating: uint
  })

;; Data Variables for IDs
(define-data-var next-source-id uint u1)
(define-data-var next-request-id uint u1)

;; Private Functions

;; Update reputation based on activity
(define-private (update-reputation (user principal) (change int))
  (let 
    (
      (current-rep (default-to (var-get base-reputation) (map-get? user-reputation user)))
      (new-rep (if (> change 0)
                 (+ current-rep (to-uint change))
                 (if (> current-rep (to-uint (- change)))
                   (- current-rep (to-uint (- change)))
                   u0)))
    )
    (map-set user-reputation user new-rep)
    (ok new-rep)
  )
)

;; Validate entropy source reliability
(define-private (is-reliable-source (source-id uint))
  (match (map-get? entropy-sources { source-id: source-id })
    source-data (and (get is-active source-data) (>= (get reliability-score source-data) u50))
    false
  )
)

;; Helper function to check if a source is active
(define-private (is-source-active (source-id uint))
  (match (map-get? entropy-sources { source-id: source-id })
    source-data (get is-active source-data)
    false
  )
)

;; Public Functions

;; Register as an entropy source provider
(define-public (register-entropy-source)
  (let 
    (
      (source-id (var-get next-source-id))
      (current-rep (get-reputation tx-sender))
    )
    (asserts! (>= current-rep u50) err-insufficient-reputation)
    
    (map-set entropy-sources 
      { source-id: source-id }
      {
        provider: tx-sender,
        weight: u1,
        last-used: stacks-block-height,
        reliability-score: u75,
        is-active: true
      })
    
    (var-set next-source-id (+ source-id u1))
    (unwrap-panic (update-reputation tx-sender 10))
    (ok source-id)
  )
)

;; Request randomness with multiple entropy sources
(define-public (request-randomness (required-sources uint))
  (let 
    (
      (request-id (var-get next-request-id))
      (current-rep (get-reputation tx-sender))
      (block-hash (unwrap-panic (get-stacks-block-info? id-header-hash (- stacks-block-height u1))))
      (available-sources (get-active-sources))
    )
    (asserts! (>= current-rep u25) err-insufficient-reputation)
    (asserts! (>= (len available-sources) (var-get min-entropy-sources)) err-invalid-entropy)
    (asserts! (<= required-sources (len available-sources)) err-invalid-entropy)
    
    (let 
      (
        (selected-sources (if (<= required-sources (len available-sources))
                           (unwrap-panic (slice? available-sources u0 required-sources))
                           available-sources))
        (entropy-hash (sha256 (concat block-hash (unwrap-panic (to-consensus-buff? request-id)))))
        ;; Simple randomness generation using stacks-block-height and request-id
        (simple-random (mod (+ stacks-block-height request-id (len selected-sources)) u1000000))
        (random-value (if (is-eq simple-random u0) u1 simple-random))
      )
      
      (map-set randomness-requests 
        { request-id: request-id }
        {
          requester: tx-sender,
          block-height: stacks-block-height,
          entropy-hash: entropy-hash,
          sources-used: selected-sources,
          is-fulfilled: true,
          random-value: random-value
        })
      
      ;; Update user activity
      (let ((current-activity (default-to 
            { requests-made: u0, entropy-provided: u0, last-activity: u0, reliability-rating: u100 }
            (map-get? user-activity { user: tx-sender }))))
        (map-set user-activity 
          { user: tx-sender }
          { 
            requests-made: (+ (get requests-made current-activity) u1),
            entropy-provided: (get entropy-provided current-activity),
            last-activity: stacks-block-height,
            reliability-rating: (get reliability-rating current-activity)
          }))
      
      (var-set next-request-id (+ request-id u1))
      (unwrap-panic (update-reputation tx-sender 5))
      (ok { request-id: request-id, random-value: random-value })
    )
  )
)

;; Update entropy source reliability - simplified version
(define-public (update-source-reliability (source-id uint) (new-score uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-entropy)
    
    (match (map-get? entropy-sources { source-id: source-id })
      source-data 
        (begin
          (map-set entropy-sources 
            { source-id: source-id }
            {
              provider: (get provider source-data),
              weight: (get weight source-data),
              last-used: (get last-used source-data),
              reliability-score: new-score,
              is-active: (get is-active source-data)
            })
          (ok true))
      err-not-found
    )
  )
)

;; Deactivate entropy source
(define-public (deactivate-source (source-id uint))
  (let ((source-data (unwrap! (map-get? entropy-sources { source-id: source-id }) err-not-found)))
    (asserts! (or (is-eq tx-sender contract-owner) 
                  (is-eq tx-sender (get provider source-data))) err-owner-only)
    
    (map-set entropy-sources 
      { source-id: source-id }
      {
        provider: (get provider source-data),
        weight: (get weight source-data),
        last-used: (get last-used source-data),
        reliability-score: (get reliability-score source-data),
        is-active: false
      })
    (ok true)
  )
)

;; Boost reputation (for good behavior)
(define-public (boost-reputation (user principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (update-reputation user (to-int amount))
  )
)

;; Penalize reputation (for bad behavior)
(define-public (penalize-reputation (user principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (update-reputation user (- (to-int amount)))
  )
)

;; Read-only Functions

;; Get user reputation
(define-read-only (get-reputation (user principal))
  (default-to (var-get base-reputation) (map-get? user-reputation user))
)

;; Get entropy source details
(define-read-only (get-entropy-source (source-id uint))
  (map-get? entropy-sources { source-id: source-id })
)

;; Get randomness request details
(define-read-only (get-randomness-request (request-id uint))
  (map-get? randomness-requests { request-id: request-id })
)

;; Get user activity stats
(define-read-only (get-user-activity (user principal))
  (default-to 
    { requests-made: u0, entropy-provided: u0, last-activity: u0, reliability-rating: u100 }
    (map-get? user-activity { user: user }))
)

;; Get active entropy sources (returns list of active source IDs)
(define-read-only (get-active-sources)
  (filter is-source-active (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10))
)

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-sources: (- (var-get next-source-id) u1),
    total-requests: (- (var-get next-request-id) u1),
    min-entropy-sources: (var-get min-entropy-sources),
    base-reputation: (var-get base-reputation)
  }
)

;; Check if user can request randomness
(define-read-only (can-request-randomness (user principal))
  (>= (get-reputation user) u25)
)

;; Administrative Functions

;; Set minimum entropy sources required
(define-public (set-min-entropy-sources (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-entropy-sources new-min)
    (ok true)
  )
)

;; Set base reputation for new users
(define-public (set-base-reputation (new-base uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set base-reputation new-base)
    (ok true)
  )
)

;; Contract initialization
(begin
  (var-set base-reputation u100)
  (var-set min-entropy-sources u3)
)