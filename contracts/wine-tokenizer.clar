;; title: wine-tokenizer
;; version: 1.0.0
;; summary: Tokenizes wine bottles and manages provenance
;; description: Comprehensive wine tokenization system with authentication, storage tracking,
;;              and ownership management for fine wine investment

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-tokenized (err u103))
(define-constant err-not-authenticated (err u104))
(define-constant err-invalid-storage (err u105))
(define-constant err-transfer-failed (err u106))

;; Data Variables
(define-data-var wine-token-count uint u0)
(define-data-var next-token-id uint u1)

;; Data Maps
(define-map wine-tokens
  uint
  {
    producer: (string-utf8 100),
    wine-name: (string-utf8 100),
    vintage: uint,
    region: (string-utf8 50),
    varietal: (string-utf8 50),
    bottle-size: uint,
    authenticated: bool,
    current-owner: principal,
    tokenized-at: uint,
    last-updated: uint
  }
)

(define-map wine-provenance
  uint
  {
    origin: (string-utf8 100),
    production-date: uint,
    certification-hash: (buff 32),
    authenticator: (optional principal),
    authentication-date: (optional uint),
    acquisition-history: (list 10 principal)
  }
)

(define-map wine-storage
  uint
  {
    storage-facility: (string-utf8 100),
    facility-address: (string-utf8 200),
    temperature: uint,
    humidity: uint,
    storage-start: uint,
    last-inspection: uint,
    insured: bool
  }
)

(define-map wine-metadata
  uint
  {
    alcohol-content: uint,
    rating: (optional uint),
    tasting-notes: (optional (string-utf8 500)),
    awards: (list 5 (string-utf8 100)),
    expert-score: (optional uint),
    peak-drinking-window: (optional uint)
  }
)

(define-map wine-valuation
  uint
  {
    initial-value: uint,
    current-value: uint,
    last-appraisal: uint,
    appraisal-count: uint,
    market-trend: (string-ascii 20)
  }
)

(define-map fractional-ownership
  {token-id: uint, owner: principal}
  {
    shares: uint,
    acquired-at: uint,
    acquisition-price: uint
  }
)

(define-map storage-facilities
  (string-utf8 100)
  {
    authorized: bool,
    capacity: uint,
    current-inventory: uint,
    certification: (buff 32)
  }
)

(define-map transfer-history
  {token-id: uint, index: uint}
  {
    from: principal,
    to: principal,
    transferred-at: uint,
    price: uint
  }
)

(define-map owner-portfolio
  {owner: principal, index: uint}
  uint
)

(define-map owner-token-count
  principal
  uint
)

;; Public Functions

(define-public (tokenize-wine
    (producer (string-utf8 100))
    (wine-name (string-utf8 100))
    (vintage uint)
    (region (string-utf8 50))
    (varietal (string-utf8 50))
    (bottle-size uint)
    (certification-hash (buff 32))
    (storage-facility (string-utf8 100)))
  (let
    (
      (token-id (var-get next-token-id))
      (owner-count (default-to u0 (map-get? owner-token-count tx-sender)))
    )
    (asserts! (> vintage u1900) err-unauthorized)
    (asserts! (> bottle-size u0) err-unauthorized)
    
    (map-set wine-tokens token-id {
      producer: producer,
      wine-name: wine-name,
      vintage: vintage,
      region: region,
      varietal: varietal,
      bottle-size: bottle-size,
      authenticated: false,
      current-owner: tx-sender,
      tokenized-at: stacks-block-height,
      last-updated: stacks-block-height
    })
    
    (map-set wine-provenance token-id {
      origin: region,
      production-date: vintage,
      certification-hash: certification-hash,
      authenticator: none,
      authentication-date: none,
      acquisition-history: (list tx-sender)
    })
    
    (map-set wine-storage token-id {
      storage-facility: storage-facility,
      facility-address: u"",
      temperature: u55,
      humidity: u70,
      storage-start: stacks-block-height,
      last-inspection: stacks-block-height,
      insured: false
    })
    
    (map-set wine-valuation token-id {
      initial-value: u0,
      current-value: u0,
      last-appraisal: stacks-block-height,
      appraisal-count: u0,
      market-trend: "stable"
    })
    
    (map-set owner-portfolio {owner: tx-sender, index: owner-count} token-id)
    (map-set owner-token-count tx-sender (+ owner-count u1))
    
    (var-set next-token-id (+ token-id u1))
    (var-set wine-token-count (+ (var-get wine-token-count) u1))
    
    (ok token-id)
  )
)

(define-public (authenticate-wine (token-id uint) (authenticator principal))
  (let
    (
      (wine (unwrap! (map-get? wine-tokens token-id) err-not-found))
      (provenance (unwrap! (map-get? wine-provenance token-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set wine-tokens token-id
      (merge wine {authenticated: true, last-updated: stacks-block-height})
    )
    
    (map-set wine-provenance token-id
      (merge provenance {
        authenticator: (some authenticator),
        authentication-date: (some stacks-block-height)
      })
    )
    
    (ok true)
  )
)

(define-public (update-storage-conditions
    (token-id uint)
    (temperature uint)
    (humidity uint))
  (let
    (
      (wine (unwrap! (map-get? wine-tokens token-id) err-not-found))
      (storage (unwrap! (map-get? wine-storage token-id) err-not-found))
    )
    (asserts! (is-eq (get current-owner wine) tx-sender) err-unauthorized)
    
    (map-set wine-storage token-id
      (merge storage {
        temperature: temperature,
        humidity: humidity,
        last-inspection: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (update-valuation
    (token-id uint)
    (new-value uint)
    (market-trend (string-ascii 20)))
  (let
    (
      (wine (unwrap! (map-get? wine-tokens token-id) err-not-found))
      (valuation (unwrap! (map-get? wine-valuation token-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set wine-valuation token-id
      (merge valuation {
        current-value: new-value,
        last-appraisal: stacks-block-height,
        appraisal-count: (+ (get appraisal-count valuation) u1),
        market-trend: market-trend
      })
    )
    
    (ok true)
  )
)

(define-public (transfer-wine (token-id uint) (new-owner principal) (price uint))
  (let
    (
      (wine (unwrap! (map-get? wine-tokens token-id) err-not-found))
      (transfer-count (default-to u0 (map-get? owner-token-count new-owner)))
    )
    (asserts! (is-eq (get current-owner wine) tx-sender) err-unauthorized)
    (asserts! (get authenticated wine) err-not-authenticated)
    
    (map-set wine-tokens token-id
      (merge wine {current-owner: new-owner, last-updated: stacks-block-height})
    )
    
    (map-set transfer-history {token-id: token-id, index: u0} {
      from: tx-sender,
      to: new-owner,
      transferred-at: stacks-block-height,
      price: price
    })
    
    (map-set owner-portfolio {owner: new-owner, index: transfer-count} token-id)
    (map-set owner-token-count new-owner (+ transfer-count u1))
    
    (ok true)
  )
)

(define-public (set-metadata
    (token-id uint)
    (alcohol-content uint)
    (rating (optional uint))
    (expert-score (optional uint)))
  (let
    (
      (wine (unwrap! (map-get? wine-tokens token-id) err-not-found))
    )
    (asserts! (is-eq (get current-owner wine) tx-sender) err-unauthorized)
    
    (map-set wine-metadata token-id {
      alcohol-content: alcohol-content,
      rating: rating,
      tasting-notes: none,
      awards: (list),
      expert-score: expert-score,
      peak-drinking-window: none
    })
    
    (ok true)
  )
)

(define-public (authorize-storage-facility
    (facility-name (string-utf8 100))
    (capacity uint)
    (certification (buff 32)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set storage-facilities facility-name {
      authorized: true,
      capacity: capacity,
      current-inventory: u0,
      certification: certification
    })
    
    (ok true)
  )
)

(define-public (update-insurance-status (token-id uint) (insured bool))
  (let
    (
      (wine (unwrap! (map-get? wine-tokens token-id) err-not-found))
      (storage (unwrap! (map-get? wine-storage token-id) err-not-found))
    )
    (asserts! (is-eq (get current-owner wine) tx-sender) err-unauthorized)
    
    (map-set wine-storage token-id
      (merge storage {insured: insured})
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-wine-token (token-id uint))
  (ok (map-get? wine-tokens token-id))
)

(define-read-only (get-wine-provenance (token-id uint))
  (ok (map-get? wine-provenance token-id))
)

(define-read-only (get-wine-storage (token-id uint))
  (ok (map-get? wine-storage token-id))
)

(define-read-only (get-wine-metadata (token-id uint))
  (ok (map-get? wine-metadata token-id))
)

(define-read-only (get-wine-valuation (token-id uint))
  (ok (map-get? wine-valuation token-id))
)

(define-read-only (get-transfer-history (token-id uint) (index uint))
  (ok (map-get? transfer-history {token-id: token-id, index: index}))
)

(define-read-only (get-owner-portfolio (owner principal) (index uint))
  (match (map-get? owner-portfolio {owner: owner, index: index})
    token-id (ok (some token-id))
    (ok none)
  )
)

(define-read-only (get-owner-token-count (owner principal))
  (ok (default-to u0 (map-get? owner-token-count owner)))
)

(define-read-only (get-total-wine-tokens)
  (ok (var-get wine-token-count))
)

(define-read-only (is-wine-authenticated (token-id uint))
  (match (map-get? wine-tokens token-id)
    wine (ok (get authenticated wine))
    (ok false)
  )
)

(define-read-only (get-wine-owner (token-id uint))
  (match (map-get? wine-tokens token-id)
    wine (ok (some (get current-owner wine)))
    (ok none)
  )
)

(define-read-only (get-storage-facility (facility-name (string-utf8 100)))
  (ok (map-get? storage-facilities facility-name))
)

