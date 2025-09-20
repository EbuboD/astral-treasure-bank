;; astral-treasure-bank
;; Built for secure artifact preservation and controlled interaction frameworks

;; -----------------------------
;; System Configuration Parameters
;; -----------------------------
(define-constant NEXUS-OVERSEER tx-sender)

;; Operation status indicators for various system responses  
(define-constant STATUS-ARTIFACT-MISSING (err u301))
(define-constant STATUS-TARGET-INVALID (err u306))
(define-constant STATUS-ACCESS-DENIED (err u307))
(define-constant STATUS-OBSERVATION-BLOCKED (err u308))
(define-constant STATUS-ARTIFACT-EXISTS (err u302))
(define-constant STATUS-POWER-INVALID (err u304))
(define-constant STATUS-INSUFFICIENT-RIGHTS (err u305))
(define-constant STATUS-IDENTIFIER-CORRUPT (err u303))

;; -----------------------------
;; Access Control Infrastructure  
;; -----------------------------

;; Quantum artifact observation privileges mapping
(define-map observer-access-matrix
  { artifact-id: uint, watcher: principal }
  { access-authorized: bool }
)

;; System-wide artifact counting mechanism
(define-data-var total-artifacts-registered uint u0)

;; Primary artifact data storage repository
(define-map artifact-data-vault
  { artifact-id: uint }
  {
    identifier-name: (string-ascii 64),
    guardian-principal: principal,
    power-rating: uint,
    creation-block-height: uint,
    historical-record: (string-ascii 128),
    category-tags: (list 10 (string-ascii 32))
  }
)

;; -----------------------------
;; Internal Verification Functions
;; -----------------------------

;; Check for artifact presence in vault system
(define-private (artifact-exists-in-vault? (artifact-id uint))
  (is-some (map-get? artifact-data-vault { artifact-id: artifact-id }))
)

;; Validate individual category tag format and constraints
(define-private (validate-single-tag? (tag (string-ascii 32)))
  (and 
    (> (len tag) u0)
    (< (len tag) u33)
  )
)

;; Comprehensive category tag list validation
(define-private (validate-complete-tag-set? (tag-list (list 10 (string-ascii 32))))
  (and
    (> (len tag-list) u0)
    (<= (len tag-list) u10)
    (is-eq (len (filter validate-single-tag? tag-list)) (len tag-list))
  )
)

;; String length boundary validation utility
(define-private (check-string-limits (text-content (string-ascii 64)) (min-size uint) (max-size uint))
  (and 
    (>= (len text-content) min-size)
    (<= (len text-content) max-size)
  )
)

;; Guardian authority verification for artifacts
(define-private (verify-guardian-status? (artifact-id uint) (potential-guardian principal))
  (match (map-get? artifact-data-vault { artifact-id: artifact-id })
    artifact-info (is-eq (get guardian-principal artifact-info) potential-guardian)
    false
  )
)

;; Power rating extraction from artifact records
(define-private (get-artifact-power-level (artifact-id uint))
  (default-to u0 
    (get power-rating 
      (map-get? artifact-data-vault { artifact-id: artifact-id })
    )
  )
)

;; Increment system artifact counter safely
(define-private (increment-artifact-registry)
  (let ((current-count (var-get total-artifacts-registered)))
    (var-set total-artifacts-registered (+ current-count u1))
    (ok current-count)
  )
)

;; -----------------------------
;; Public Interface Functions
;; -----------------------------

;; Primary artifact registration endpoint
(define-public (create-new-artifact (name-identifier (string-ascii 64)) (power-level uint) (history-data (string-ascii 128)) (tag-categories (list 10 (string-ascii 32))))
  (let
    (
      (next-artifact-id (+ (var-get total-artifacts-registered) u1))
    )
    ;; Comprehensive input validation checks
    (asserts! (and (> (len name-identifier) u0) (< (len name-identifier) u65)) STATUS-IDENTIFIER-CORRUPT)
    (asserts! (and (> power-level u0) (< power-level u1000000000)) STATUS-POWER-INVALID)
    (asserts! (and (> (len history-data) u0) (< (len history-data) u129)) STATUS-IDENTIFIER-CORRUPT)
    (asserts! (validate-complete-tag-set? tag-categories) STATUS-IDENTIFIER-CORRUPT)

    ;; Store artifact information in vault
    (map-insert artifact-data-vault
      { artifact-id: next-artifact-id }
      {
        identifier-name: name-identifier,
        guardian-principal: tx-sender,
        power-rating: power-level,
        creation-block-height: block-height,
        historical-record: history-data,
        category-tags: tag-categories
      }
    )

    ;; Grant initial access permissions to creator
    (map-insert observer-access-matrix
      { artifact-id: next-artifact-id, watcher: tx-sender }
      { access-authorized: true }
    )

    ;; Update global counters and return identifier
    (var-set total-artifacts-registered next-artifact-id)
    (ok next-artifact-id)
  )
)

;; Historical record retrieval function
(define-public (retrieve-artifact-history (artifact-id uint))
  (let
    (
      (artifact-info (unwrap! (map-get? artifact-data-vault { artifact-id: artifact-id }) STATUS-ARTIFACT-MISSING))
    )
    (ok (get historical-record artifact-info))
  )
)

;; Observer permission verification endpoint
(define-public (check-watcher-permissions (artifact-id uint) (watcher-principal principal))
  (let
    (
      (permission-record (map-get? observer-access-matrix { artifact-id: artifact-id, watcher: watcher-principal }))
    )
    (ok (is-some permission-record))
  )
)

;; Category tag count calculation
(define-public (calculate-tag-quantity (artifact-id uint))
  (let
    (
      (artifact-info (unwrap! (map-get? artifact-data-vault { artifact-id: artifact-id }) STATUS-ARTIFACT-MISSING))
    )
    (ok (len (get category-tags artifact-info)))
  )
)

;; Name identifier format validation
(define-public (verify-identifier-structure (name-input (string-ascii 64)))
  (ok (and (> (len name-input) u0) (<= (len name-input) u64)))
)

;; Guardian transfer operation
(define-public (transfer-artifact-ownership (artifact-id uint) (new-guardian principal))
  (let
    (
      (current-artifact-data (unwrap! (map-get? artifact-data-vault { artifact-id: artifact-id }) STATUS-ARTIFACT-MISSING))
    )
    (asserts! (artifact-exists-in-vault? artifact-id) STATUS-ARTIFACT-MISSING)
    (asserts! (is-eq (get guardian-principal current-artifact-data) tx-sender) STATUS-INSUFFICIENT-RIGHTS)

    ;; Execute ownership transfer
    (map-set artifact-data-vault
      { artifact-id: artifact-id }
      (merge current-artifact-data { guardian-principal: new-guardian })
    )
    (ok true)
  )
)

;; Artifact record modification system
(define-public (update-artifact-details (artifact-id uint) (new-name (string-ascii 64)) (new-power uint) (new-history (string-ascii 128)) (new-tags (list 10 (string-ascii 32))))
  (let
    (
      (current-data (unwrap! (map-get? artifact-data-vault { artifact-id: artifact-id }) STATUS-ARTIFACT-MISSING))
    )
    ;; Authority and validation checks
    (asserts! (artifact-exists-in-vault? artifact-id) STATUS-ARTIFACT-MISSING)
    (asserts! (is-eq (get guardian-principal current-data) tx-sender) STATUS-INSUFFICIENT-RIGHTS)
    (asserts! (and (> (len new-name) u0) (< (len new-name) u65)) STATUS-IDENTIFIER-CORRUPT)
    (asserts! (and (> new-power u0) (< new-power u1000000000)) STATUS-POWER-INVALID)
    (asserts! (and (> (len new-history) u0) (< (len new-history) u129)) STATUS-IDENTIFIER-CORRUPT)
    (asserts! (validate-complete-tag-set? new-tags) STATUS-IDENTIFIER-CORRUPT)

    ;; Apply updates to vault storage
    (map-set artifact-data-vault
      { artifact-id: artifact-id }
      (merge current-data { 
        identifier-name: new-name, 
        power-rating: new-power, 
        historical-record: new-history, 
        category-tags: new-tags 
      })
    )
    (ok true)
  )
)

;; Artifact removal from system vault
(define-public (remove-artifact-from-vault (artifact-id uint))
  (let
    (
      (target-artifact (unwrap! (map-get? artifact-data-vault { artifact-id: artifact-id }) STATUS-ARTIFACT-MISSING))
    )
    (asserts! (artifact-exists-in-vault? artifact-id) STATUS-ARTIFACT-MISSING)
    (asserts! (is-eq (get guardian-principal target-artifact) tx-sender) STATUS-INSUFFICIENT-RIGHTS)

    ;; Execute artifact removal
    (map-delete artifact-data-vault { artifact-id: artifact-id })
    (ok true)
  )
)

