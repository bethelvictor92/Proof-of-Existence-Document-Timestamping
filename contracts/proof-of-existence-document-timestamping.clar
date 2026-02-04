(define-constant CONTRACT_OWNER tx-sender)

(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_DOCUMENT_EXISTS (err u101))
(define-constant ERR_DOCUMENT_NOT_FOUND (err u102))
(define-constant ERR_INVALID_HASH (err u103))
(define-constant ERR_INVALID_DESCRIPTION (err u104))
(define-constant ERR_INVALID_PRINCIPAL (err u105))
(define-constant ERR_TRANSFER_TO_SELF (err u106))
(define-constant ERR_TRANSFER_LIMIT_EXCEEDED (err u107))
(define-constant ERR_DOCUMENT_EXPIRED (err u108))
(define-constant ERR_INVALID_EXPIRATION (err u109))
(define-constant ERR_ALREADY_EXPIRED (err u110))
(define-constant ERR_ALREADY_ENDORSED (err u111))
(define-constant ERR_NOT_ENDORSED (err u112))
 
(define-constant ERR_INVALID_CID (err u117))
(define-constant ERR_CID_TAKEN (err u118))

(define-data-var total-documents uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-transfers uint u0)
(define-data-var total-renewals uint u0)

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

(define-map document-endorsements
  { document-hash: (buff 64), endorser: principal }
  { endorsed: bool }
)

(define-map document-endorsement-count
  { document-hash: (buff 64) }
  { count: uint }
)

(define-map document-expiration
  { document-hash: (buff 64) }
  {
    expiration-block: uint,
    expiration-enabled: bool,
    renewal-count: uint,
    last-renewal-block: uint
  }
)

(define-map document-renewal-history
  { document-hash: (buff 64), renewal-id: uint }
  {
    renewed-by: principal,
    renewal-block: uint,
    new-expiration-block: uint,
    previous-expiration-block: uint
  }
)
 
(define-map document-cid
  { document-hash: (buff 64) }
  { cid: (string-ascii 128) }
)
 
(define-map cid-index
  { cid: (string-ascii 128) }
  { document-hash: (buff 64) }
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

(define-public (set-document-expiration (document-hash (buff 64)) (expiration-blocks uint))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (current-height stacks-block-height)
      (new-expiration-block (+ current-height expiration-blocks))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)
    (asserts! (> expiration-blocks u0) ERR_INVALID_EXPIRATION)

    (map-set document-expiration
      { document-hash: document-hash }
      {
        expiration-block: new-expiration-block,
        expiration-enabled: true,
        renewal-count: u0,
        last-renewal-block: current-height
      }
    )

    (ok new-expiration-block)
  )
)

(define-public (renew-document (document-hash (buff 64)) (extension-blocks uint))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (current-height stacks-block-height)
      (expiration-data (unwrap! (map-get? document-expiration { document-hash: document-hash }) ERR_INVALID_EXPIRATION))
      (current-expiration (get expiration-block expiration-data))
      (is-enabled (get expiration-enabled expiration-data))
      (renewal-count (get renewal-count expiration-data))
      (new-renewal-count (+ renewal-count u1))
      (new-expiration-block (+ current-expiration extension-blocks))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)
    (asserts! is-enabled ERR_INVALID_EXPIRATION)
    (asserts! (> extension-blocks u0) ERR_INVALID_EXPIRATION)
    (asserts! (>= current-height current-expiration) ERR_ALREADY_EXPIRED)

    (map-set document-expiration
      { document-hash: document-hash }
      {
        expiration-block: new-expiration-block,
        expiration-enabled: true,
        renewal-count: new-renewal-count,
        last-renewal-block: current-height
      }
    )

    (map-set document-renewal-history
      { document-hash: document-hash, renewal-id: new-renewal-count }
      {
        renewed-by: tx-sender,
        renewal-block: current-height,
        new-expiration-block: new-expiration-block,
        previous-expiration-block: current-expiration
      }
    )

    (var-set total-renewals (+ (var-get total-renewals) u1))
    (ok new-expiration-block)
  )
)

(define-public (disable-document-expiration (document-hash (buff 64)))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (expiration-data (unwrap! (map-get? document-expiration { document-hash: document-hash }) ERR_INVALID_EXPIRATION))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)

    (map-set document-expiration
      { document-hash: document-hash }
      (merge expiration-data { expiration-enabled: false })
    )

    (ok true)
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

(define-read-only (get-expiration-info (document-hash (buff 64)))
  (map-get? document-expiration { document-hash: document-hash })
)

(define-read-only (is-document-expired (document-hash (buff 64)))
  (let
    (
      (current-height stacks-block-height)
      (expiration-data (map-get? document-expiration { document-hash: document-hash }))
    )
    (match expiration-data
      exp-info (and (get expiration-enabled exp-info) (< (get expiration-block exp-info) current-height))
      false
    )
  )
)

(define-read-only (is-document-valid (document-hash (buff 64)))
  (let
    (
      (document-exists-check (document-exists document-hash))
      (is-expired (is-document-expired document-hash))
    )
    (and document-exists-check (not is-expired))
  )
)

(define-read-only (get-blocks-until-expiration (document-hash (buff 64)))
  (let
    (
      (current-height stacks-block-height)
      (expiration-data (map-get? document-expiration { document-hash: document-hash }))
    )
    (match expiration-data
      exp-info (if (get expiration-enabled exp-info)
                 (let
                   (
                     (exp-block (get expiration-block exp-info))
                   )
                   (if (> exp-block current-height)
                     (some (- exp-block current-height))
                     (some u0)
                   )
                 )
                 none
               )
      none
    )
  )
)

(define-read-only (get-renewal-history (document-hash (buff 64)) (renewal-id uint))
  (map-get? document-renewal-history { document-hash: document-hash, renewal-id: renewal-id })
)

(define-read-only (get-document-renewal-count (document-hash (buff 64)))
  (match (map-get? document-expiration { document-hash: document-hash })
    exp-info (get renewal-count exp-info)
    u0
  )
)

(define-read-only (get-total-renewals)
  (var-get total-renewals)
)

(define-read-only (has-expiration-enabled (document-hash (buff 64)))
  (match (map-get? document-expiration { document-hash: document-hash })
    exp-info (get expiration-enabled exp-info)
    false
  )
)

(define-read-only (get-last-renewal-block (document-hash (buff 64)))
  (match (map-get? document-expiration { document-hash: document-hash })
    exp-info (some (get last-renewal-block exp-info))
    none
  )
)

(define-read-only (get-document-stats)
  {
    total-documents: (var-get total-documents),
    total-transfers: (var-get total-transfers),
    total-renewals: (var-get total-renewals),
    contract-paused: (var-get contract-paused),
    contract-owner: CONTRACT_OWNER
  }
)

(define-public (endorse-document (document-hash (buff 64)))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (already (is-some (map-get? document-endorsements { document-hash: document-hash, endorser: tx-sender })))
      (current-count (get count (default-to { count: u0 } (map-get? document-endorsement-count { document-hash: document-hash }))))
      (new-count (+ current-count u1))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq tx-sender current-owner)) ERR_UNAUTHORIZED)
    (asserts! (not already) ERR_ALREADY_ENDORSED)

    (map-set document-endorsements
      { document-hash: document-hash, endorser: tx-sender }
      { endorsed: true }
    )

    (map-set document-endorsement-count
      { document-hash: document-hash }
      { count: new-count }
    )

    (ok true)
  )
)

(define-public (withdraw-endorsement (document-hash (buff 64)))
  (let
    (
      (existing (map-get? document-endorsements { document-hash: document-hash, endorser: tx-sender }))
      (current-count (get count (default-to { count: u0 } (map-get? document-endorsement-count { document-hash: document-hash }))))
      (new-count (if (> current-count u0) (- current-count u1) u0))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-some existing) ERR_NOT_ENDORSED)

    (map-delete document-endorsements { document-hash: document-hash, endorser: tx-sender })

    (map-set document-endorsement-count
      { document-hash: document-hash }
      { count: new-count }
    )

    (ok true)
  )
)

(define-read-only (has-endorsed (document-hash (buff 64)) (user principal))
  (is-some (map-get? document-endorsements { document-hash: document-hash, endorser: user }))
)

(define-read-only (get-document-endorsement-count (document-hash (buff 64)))
  (get count (default-to { count: u0 } (map-get? document-endorsement-count { document-hash: document-hash })))
)
 
(define-constant ERR_REQUEST_EXISTS (err u113))
(define-constant ERR_NO_ACTIVE_REQUEST (err u114))
(define-constant ERR_NOT_REQUESTED_OWNER (err u115))
(define-constant ERR_STALE_REQUEST (err u116))

(define-map transfer-requests
  { document-hash: (buff 64) }
  {
    from-owner: principal,
    to-owner: principal,
    request-block: uint,
    request-timestamp: uint
  }
)

(define-public (request-transfer (document-hash (buff 64)) (proposed-owner principal))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (existing (map-get? transfer-requests { document-hash: document-hash }))
      (current-height stacks-block-height)
      (current-time stacks-block-height)
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq current-owner proposed-owner)) ERR_TRANSFER_TO_SELF)
    (asserts! (is-none existing) ERR_REQUEST_EXISTS)
    (map-set transfer-requests
      { document-hash: document-hash }
      {
        from-owner: current-owner,
        to-owner: proposed-owner,
        request-block: current-height,
        request-timestamp: current-time
      }
    )
    (ok true)
  )
)

(define-public (accept-transfer (document-hash (buff 64)))
  (let
    (
      (request-data (unwrap! (map-get? transfer-requests { document-hash: document-hash }) ERR_NO_ACTIVE_REQUEST))
      (desired-owner (get to-owner request-data))
      (from-owner (get from-owner request-data))
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (current-height stacks-block-height)
      (current-time stacks-block-height)
      (transfer-count (get count (default-to { count: u0 } (map-get? document-transfer-count { document-hash: document-hash }))))
      (new-transfer-count (+ transfer-count u1))
      (current-owner-count (get-user-document-count current-owner))
      (new-owner-count (get-user-document-count desired-owner))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender desired-owner) ERR_NOT_REQUESTED_OWNER)
    (asserts! (is-eq current-owner from-owner) ERR_STALE_REQUEST)
    (asserts! (<= new-transfer-count u10) ERR_TRANSFER_LIMIT_EXCEEDED)
    (map-set document-proofs
      { document-hash: document-hash }
      (merge document-data { submitter: desired-owner })
    )
    (map-set document-transfers
      { document-hash: document-hash, transfer-id: new-transfer-count }
      {
        from-owner: current-owner,
        to-owner: desired-owner,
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
      { user: desired-owner }
      { count: (+ new-owner-count u1) }
    )
    (var-set total-transfers (+ (var-get total-transfers) u1))
    (map-delete transfer-requests { document-hash: document-hash })
    (ok new-transfer-count)
  )
)

(define-public (cancel-transfer-request (document-hash (buff 64)))
  (let
    (
      (request-data (unwrap! (map-get? transfer-requests { document-hash: document-hash }) ERR_NO_ACTIVE_REQUEST))
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)
    (map-delete transfer-requests { document-hash: document-hash })
    (ok true)
  )
)

(define-read-only (get-transfer-request (document-hash (buff 64)))
  (map-get? transfer-requests { document-hash: document-hash })
)

(define-read-only (has-transfer-request (document-hash (buff 64)))
  (is-some (map-get? transfer-requests { document-hash: document-hash }))
)
 
(define-public (set-document-cid (document-hash (buff 64)) (cid (string-ascii 128)))
  (let
    (
      (document-data (unwrap! (map-get? document-proofs { document-hash: document-hash }) ERR_DOCUMENT_NOT_FOUND))
      (current-owner (get submitter document-data))
      (existing (map-get? document-cid { document-hash: document-hash }))
      (existing-index (map-get? cid-index { cid: cid }))
    )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender current-owner) ERR_UNAUTHORIZED)
    (asserts! (> (len cid) u0) ERR_INVALID_CID)
    (match existing-index
      idx (asserts! (is-eq (get document-hash idx) document-hash) ERR_CID_TAKEN)
      true
    )
    (match existing
      data (begin (map-delete cid-index { cid: (get cid data) }) true)
      true
    )
    (map-set document-cid
      { document-hash: document-hash }
      { cid: cid }
    )
    (map-set cid-index
      { cid: cid }
      { document-hash: document-hash }
    )
    (ok true)
  )
)
 
(define-read-only (get-document-cid (document-hash (buff 64)))
  (match (map-get? document-cid { document-hash: document-hash })
    data (some (get cid data))
    none
  )
)
 
(define-read-only (get-document-by-cid (cid (string-ascii 128)))
  (let
    (
      (index (map-get? cid-index { cid: cid }))
    )
    (match index
      idx (map-get? document-proofs { document-hash: (get document-hash idx) })
      none
    )
  )
)
