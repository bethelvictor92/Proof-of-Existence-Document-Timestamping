(define-constant CONTRACT_OWNER tx-sender)

(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_DOCUMENT_EXISTS (err u101))
(define-constant ERR_DOCUMENT_NOT_FOUND (err u102))
(define-constant ERR_INVALID_HASH (err u103))
(define-constant ERR_INVALID_DESCRIPTION (err u104))
(define-constant ERR_INVALID_PRINCIPAL (err u105))
(define-constant ERR_TRANSFER_TO_SELF (err u106))
(define-constant ERR_TRANSFER_LIMIT_EXCEEDED (err u107))

(define-data-var total-documents uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-transfers uint u0)

(define-map document-proofs
  { document-hash: (buff 64) }
  {
    submitter: principal,
    block-height: uint,
    timestamp: uint,
    description: (string-ascii 256),
    verified: bool
  }
)

(define-map user-document-count
  { user: principal }
  { count: uint }
)

(define-map document-by-id
  { document-id: uint }
  { document-hash: (buff 64) }
)

(define-map admin-list
  { admin: principal }
  { authorized: bool }
)

(define-map document-transfers
  { document-hash: (buff 64), transfer-id: uint }
  {
    from-owner: principal,
    to-owner: principal,
    transfer-block: uint,
    transfer-timestamp: uint
  }
)

(define-map document-transfer-count
  { document-hash: (buff 64) }
  { count: uint }
)

(define-public (submit-proof (document-hash (buff 64)) (description (string-ascii 256)))
  (let
    (
      (current-height stacks-block-height)
      (current-time stacks-block-height)
      (document-id (+ (var-get total-documents) u1))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> (len document-hash) u0) ERR_INVALID_HASH)
    (asserts! (> (len description) u0) ERR_INVALID_DESCRIPTION)
    (asserts! (is-none (map-get? document-proofs { document-hash: document-hash })) ERR_DOCUMENT_EXISTS)
    
    (map-set document-proofs
      { document-hash: document-hash }
      {
        submitter: tx-sender,
        block-height: current-height,
        timestamp: current-time,
        description: description,
        verified: false
      }
    )
    
    (map-set document-by-id
      { document-id: document-id }
      { document-hash: document-hash }
    )
    
    (map-set user-document-count
      { user: tx-sender }
      { count: (+ (get count (default-to { count: u0 } (map-get? user-document-count { user: tx-sender }))) u1) }
    )
    
    (var-set total-documents document-id)
    (ok document-id)
  )
)

(define-public (verify-document (document-hash (buff 64)) (admin principal))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (is-admin (default-to { authorized: false } (map-get? admin-list { admin: admin })))
    )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (get authorized is-admin)) ERR_UNAUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    
    (map-set document-proofs
      { document-hash: document-hash }
      (merge document-data { verified: true })
    )
    
    (ok true)
  )
)

(define-public (add-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set admin-list { admin: admin } { authorized: true })
    (ok true)
  )
)

(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-delete admin-list { admin: admin })
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-public (update-document-description (document-hash (buff 64)) (new-description (string-ascii 256)))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get submitter document-data)) ERR_UNAUTHORIZED)
    (asserts! (> (len new-description) u0) ERR_INVALID_DESCRIPTION)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    
    (map-set document-proofs
      { document-hash: document-hash }
      (merge document-data { description: new-description })
    )
    
    (ok true)
  )
)

(define-public (transfer-document (document-hash (buff 64)) (new-owner principal))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (current-height stacks-block-height)
      (current-time stacks-block-height)
      (transfer-count (get count (default-to { count: u0 } (map-get? document-transfer-count { document-hash: document-hash }))))
      (new-transfer-count (+ transfer-count u1))
      (current-owner-count (get-user-document-count current-owner))
      (new-owner-count (get-user-document-count new-owner))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq current-owner new-owner)) ERR_TRANSFER_TO_SELF)
    (asserts! (<= new-transfer-count u10) ERR_TRANSFER_LIMIT_EXCEEDED)

    (map-set document-proofs
      { document-hash: document-hash }
      (merge document-data { submitter: new-owner })
    )

    (map-set document-transfers
      { document-hash: document-hash, transfer-id: new-transfer-count }
      {
        from-owner: current-owner,
        to-owner: new-owner,
        transfer-block: current-height,
        transfer-timestamp: current-time
      }
    )

    (map-set document-transfer-count
      { document-hash: document-hash }
      { count: new-transfer-count }
    )

    (map-set user-document-count
      { user: current-owner }
      { count: (- current-owner-count u1) }
    )

    (map-set user-document-count
      { user: new-owner }
      { count: (+ new-owner-count u1) }
    )

    (var-set total-transfers (+ (var-get total-transfers) u1))
    (ok new-transfer-count)
  )
)

(define-read-only (get-proof (document-hash (buff 64)))
  (map-get? document-proofs { document-hash: document-hash })
)

(define-read-only (document-exists (document-hash (buff 64)))
  (is-some (map-get? document-proofs { document-hash: document-hash }))
)

(define-read-only (get-user-document-count (user principal))
  (get count (default-to { count: u0 } (map-get? user-document-count { user: user })))
)

(define-read-only (get-total-documents)
  (var-get total-documents)
)

(define-read-only (get-document-by-id (document-id uint))
  (let
    (
      (hash-data (map-get? document-by-id { document-id: document-id }))
    )
    (match hash-data
      some-hash (map-get? document-proofs { document-hash: (get document-hash some-hash) })
      none
    )
  )
)

(define-read-only (is-document-verified (document-hash (buff 64)))
  (match (map-get? document-proofs { document-hash: document-hash })
    document-data (get verified document-data)
    false
  )
)

(define-read-only (get-document-submitter (document-hash (buff 64)))
  (match (map-get? document-proofs { document-hash: document-hash })
    document-data (some (get submitter document-data))
    none
  )
)

(define-read-only (get-document-timestamp (document-hash (buff 64)))
  (match (map-get? document-proofs { document-hash: document-hash })
    document-data (some (get timestamp document-data))
    none
  )
)

(define-read-only (get-document-block-height (document-hash (buff 64)))
  (match (map-get? document-proofs { document-hash: document-hash })
    document-data (some (get block-height document-data))
    none
  )
)

(define-read-only (is-admin (user principal))
  (get authorized (default-to { authorized: false } (map-get? admin-list { admin: user })))
)

(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

(define-read-only (get-contract-owner)
  CONTRACT_OWNER
)

(define-read-only (validate-hash-format (hash (buff 64)))
  (and (> (len hash) u0) (<= (len hash) u64))
)

(define-read-only (get-proof-age (document-hash (buff 64)))
  (let
    (
      (current-height stacks-block-height)
      (document-data (map-get? document-proofs { document-hash: document-hash }))
    )
    (match document-data
      proof-data (some (- current-height (get block-height proof-data)))
      none
    )
  )
)

(define-read-only (search-documents-by-submitter (submitter principal) (limit uint) (offset uint))
  (let
    (
      (user-count (get-user-document-count submitter))
    )
    (if (> user-count u0)
      (some { submitter: submitter, count: user-count, limit: limit, offset: offset })
      none
    )
  )
)

(define-read-only (get-transfer-history (document-hash (buff 64)) (transfer-id uint))
  (map-get? document-transfers { document-hash: document-hash, transfer-id: transfer-id })
)

(define-read-only (get-document-transfer-count (document-hash (buff 64)))
  (get count (default-to { count: u0 } (map-get? document-transfer-count { document-hash: document-hash })))
)

(define-read-only (get-total-transfers)
  (var-get total-transfers)
)

(define-read-only (get-document-current-owner (document-hash (buff 64)))
  (match (map-get? document-proofs { document-hash: document-hash })
    document-data (some (get submitter document-data))
    none
  )
)

(define-read-only (has-been-transferred (document-hash (buff 64)))
  (> (get-document-transfer-count document-hash) u0)
)

(define-read-only (get-latest-transfer (document-hash (buff 64)))
  (let
    (
      (transfer-count (get-document-transfer-count document-hash))
    )
    (if (> transfer-count u0)
      (map-get? document-transfers { document-hash: document-hash, transfer-id: transfer-count })
      none
    )
  )
)

(define-read-only (get-document-stats)
  {
    total-documents: (var-get total-documents),
    total-transfers: (var-get total-transfers),
    contract-paused: (var-get contract-paused),
    contract-owner: CONTRACT_OWNER
  }
)