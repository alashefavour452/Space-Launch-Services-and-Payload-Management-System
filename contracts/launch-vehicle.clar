;; Space Launch Vehicle Management Contract
;; Manages launch vehicle registration, performance tracking, and pricing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-VEHICLE-NOT-FOUND (err u101))
(define-constant ERR-VEHICLE-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-VEHICLE-NOT-CERTIFIED (err u105))

;; Data Variables
(define-data-var next-vehicle-id uint u1)
(define-data-var contract-balance uint u0)

;; Data Maps
(define-map vehicles
  { vehicle-id: uint }
  {
    name: (string-ascii 50),
    operator: principal,
    payload-capacity: uint,
    certification-status: bool,
    total-launches: uint,
    successful-launches: uint,
    base-price: uint,
    last-maintenance: uint,
    created-at: uint
  }
)

(define-map launch-records
  { launch-id: uint }
  {
    vehicle-id: uint,
    launch-date: uint,
    payload-mass: uint,
    target-orbit: (string-ascii 30),
    success: bool,
    cost: uint,
    operator: principal
  }
)

(define-map vehicle-operators
  { operator: principal }
  { authorized: bool }
)

(define-data-var next-launch-id uint u1)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-authorized-operator (operator principal))
  (default-to false (get authorized (map-get? vehicle-operators { operator: operator })))
)

;; Vehicle Registration Functions
(define-public (register-vehicle (name (string-ascii 50)) (payload-capacity uint) (base-price uint))
  (let ((vehicle-id (var-get next-vehicle-id)))
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> payload-capacity u0) ERR-INVALID-INPUT)
    (asserts! (> base-price u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? vehicles { vehicle-id: vehicle-id })) ERR-VEHICLE-EXISTS)

    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        name: name,
        operator: tx-sender,
        payload-capacity: payload-capacity,
        certification-status: false,
        total-launches: u0,
        successful-launches: u0,
        base-price: base-price,
        last-maintenance: block-height,
        created-at: block-height
      }
    )

    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

(define-public (certify-vehicle (vehicle-id uint))
  (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { certification-status: true })
    )

    (ok true)
  )
)

;; Launch Management Functions
(define-public (schedule-launch (vehicle-id uint) (payload-mass uint) (target-orbit (string-ascii 30)))
  (let (
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND))
    (launch-id (var-get next-launch-id))
    (launch-cost (calculate-launch-cost vehicle-id payload-mass))
  )
    (asserts! (get certification-status vehicle) ERR-VEHICLE-NOT-CERTIFIED)
    (asserts! (<= payload-mass (get payload-capacity vehicle)) ERR-INVALID-INPUT)
    (asserts! (> (len target-orbit) u0) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender (get operator vehicle)) ERR-NOT-AUTHORIZED)

    (map-set launch-records
      { launch-id: launch-id }
      {
        vehicle-id: vehicle-id,
        launch-date: block-height,
        payload-mass: payload-mass,
        target-orbit: target-orbit,
        success: false,
        cost: launch-cost,
        operator: tx-sender
      }
    )

    (var-set next-launch-id (+ launch-id u1))
    (ok launch-id)
  )
)

(define-public (record-launch-outcome (launch-id uint) (success bool))
  (let (
    (launch-record (unwrap! (map-get? launch-records { launch-id: launch-id }) ERR-VEHICLE-NOT-FOUND))
    (vehicle-id (get vehicle-id launch-record))
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get operator launch-record)) ERR-NOT-AUTHORIZED)

    ;; Update launch record
    (map-set launch-records
      { launch-id: launch-id }
      (merge launch-record { success: success })
    )

    ;; Update vehicle statistics
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        total-launches: (+ (get total-launches vehicle) u1),
        successful-launches: (if success
          (+ (get successful-launches vehicle) u1)
          (get successful-launches vehicle)
        )
      })
    )

    (ok true)
  )
)

;; Pricing Functions
(define-private (calculate-launch-cost (vehicle-id uint) (payload-mass uint))
  (let ((vehicle (unwrap-panic (map-get? vehicles { vehicle-id: vehicle-id }))))
    (let (
      (base-price (get base-price vehicle))
      (capacity (get payload-capacity vehicle))
      (mass-factor (/ (* payload-mass u100) capacity))
    )
      (/ (* base-price (+ u100 mass-factor)) u100)
    )
  )
)

(define-public (update-base-price (vehicle-id uint) (new-price uint))
  (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get operator vehicle)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-INPUT)

    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { base-price: new-price })
    )

    (ok true)
  )
)

;; Maintenance Functions
(define-public (record-maintenance (vehicle-id uint))
  (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get operator vehicle)) ERR-NOT-AUTHORIZED)

    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle { last-maintenance: block-height })
    )

    (ok true)
  )
)

;; Query Functions
(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

(define-read-only (get-launch-record (launch-id uint))
  (map-get? launch-records { launch-id: launch-id })
)

(define-read-only (get-vehicle-success-rate (vehicle-id uint))
  (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
    (let (
      (total (get total-launches vehicle))
      (successful (get successful-launches vehicle))
    )
      (if (> total u0)
        (ok (/ (* successful u100) total))
        (ok u0)
      )
    )
  )
)

(define-read-only (get-launch-cost-estimate (vehicle-id uint) (payload-mass uint))
  (let ((vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) ERR-VEHICLE-NOT-FOUND)))
    (ok (calculate-launch-cost vehicle-id payload-mass))
  )
)

(define-read-only (get-next-vehicle-id)
  (var-get next-vehicle-id)
)

(define-read-only (get-next-launch-id)
  (var-get next-launch-id)
)

;; Operator Management
(define-public (authorize-operator (operator principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set vehicle-operators { operator: operator } { authorized: true })
    (ok true)
  )
)

(define-public (revoke-operator (operator principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set vehicle-operators { operator: operator } { authorized: false })
    (ok true)
  )
)
