;; title: fumigation_service_registry
;; version: 1.0.0
;; summary: Smart contract for Fumigation Service Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-INPUT u400)
(define-constant CONTRACT-OWNER tx-sender)

(define-map services
  { service-id: uint }
  {
    provider: principal,
    service-name: (string-ascii 100),
    location: (string-ascii 100),
    price-usd: uint,
    rating: uint,
    active: bool,
    created-at: uint,
    last-updated: uint
  }
)

(define-map service-requests
  { request-id: uint }
  {
    requester: principal,
    service-id: uint,
    status: (string-ascii 20),
    scheduled-date: uint,
    notes: (string-ascii 500),
    created-at: uint
  }
)

(define-map provider-profiles
  { provider: principal }
  {
    company-name: (string-ascii 100),
    license-number: (string-ascii 50),
    years-experience: uint,
    total-jobs: uint,
    verified: bool
  }
)

(define-data-var next-service-id uint u1)
(define-data-var next-request-id uint u1)
(define-data-var total-services-registered uint u0)

(define-public (register-provider
  (company-name (string-ascii 100))
  (license-number (string-ascii 50))
  (years-experience uint)
)
  (begin
    (asserts! (> (len license-number) u0) (err ERR-INVALID-INPUT))
    (map-set provider-profiles
      { provider: tx-sender }
      {
        company-name: company-name,
        license-number: license-number,
        years-experience: years-experience,
        total-jobs: u0,
        verified: false
      }
    )
    (ok true)
  )
)

(define-public (register-service
  (service-name (string-ascii 100))
  (location (string-ascii 100))
  (price-usd uint)
)
  (let
    (
      (service-id (var-get next-service-id))
      (provider (map-get? provider-profiles { provider: tx-sender }))
    )
    (asserts! (is-some provider) (err ERR-UNAUTHORIZED))
    (asserts! (> price-usd u0) (err ERR-INVALID-INPUT))
    (map-set services
      { service-id: service-id }
      {
        provider: tx-sender,
        service-name: service-name,
        location: location,
        price-usd: price-usd,
        rating: u0,
        active: true,
        created-at: burn-block-height,
        last-updated: burn-block-height
      }
    )
    (var-set next-service-id (+ service-id u1))
    (var-set total-services-registered (+ (var-get total-services-registered) u1))
    (ok service-id)
  )
)

(define-public (request-service
  (service-id uint)
  (scheduled-date uint)
  (notes (string-ascii 500))
)
  (let
    (
      (service (map-get? services { service-id: service-id }))
      (request-id (var-get next-request-id))
    )
    (asserts! (is-some service) (err ERR-NOT-FOUND))
    (asserts! (>= scheduled-date burn-block-height) (err ERR-INVALID-INPUT))
    (map-set service-requests
      { request-id: request-id }
      {
        requester: tx-sender,
        service-id: service-id,
        status: "pending",
        scheduled-date: scheduled-date,
        notes: notes,
        created-at: burn-block-height
      }
    )
    (var-set next-request-id (+ request-id u1))
    (ok request-id)
  )
)

(define-public (update-request-status
  (request-id uint)
  (new-status (string-ascii 20))
)
  (let
    (
      (request (map-get? service-requests { request-id: request-id }))
      (service (unwrap! (map-get? services { service-id: (get service-id (unwrap! request (err ERR-NOT-FOUND))) }) (err ERR-NOT-FOUND)))
    )
    (asserts! (is-some request) (err ERR-NOT-FOUND))
    (asserts! (is-eq (get provider service) tx-sender) (err ERR-UNAUTHORIZED))
    (map-set service-requests
      { request-id: request-id }
      (merge (unwrap! request (err ERR-NOT-FOUND)) { status: new-status })
    )
    (ok true)
  )
)

(define-public (rate-service
  (service-id uint)
  (rating uint)
)
  (let
    (
      (service (map-get? services { service-id: service-id }))
    )
    (asserts! (is-some service) (err ERR-NOT-FOUND))
    (asserts! (<= rating u5) (err ERR-INVALID-INPUT))
    (map-set services
      { service-id: service-id }
      (merge (unwrap! service (err ERR-NOT-FOUND)) { rating: rating, last-updated: burn-block-height })
    )
    (ok true)
  )
)

(define-read-only (get-service (service-id uint))
  (map-get? services { service-id: service-id })
)

(define-read-only (get-provider-profile (provider principal))
  (map-get? provider-profiles { provider: provider })
)

(define-read-only (get-request-details (request-id uint))
  (map-get? service-requests { request-id: request-id })
)

(define-read-only (get-total-services)
  (ok (var-get total-services-registered))
)
