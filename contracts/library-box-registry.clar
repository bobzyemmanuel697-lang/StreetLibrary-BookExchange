;; library-box-registry
;; Map street libraries with current book counts, structural condition, and community engagement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var library-counter uint u0)
(define-data-var total-books uint u0)

;; Data Maps
(define-map libraries
  { library-id: uint }
  {
    address: (string-ascii 256),
    operator: principal,
    book-count: uint,
    capacity: uint,
    condition-score: uint,
    engagement-score: uint,
    active: bool,
    registered-at: uint,
    last-updated: uint
  }
)

(define-map library-coordinates
  { library-id: uint }
  {
    latitude: int,
    longitude: int,
    region: (string-ascii 100)
  }
)

(define-map operator-libraries
  { operator: principal, library-id: uint }
  { registered: bool }
)

(define-map library-stats
  { library-id: uint }
  {
    total-visits: uint,
    total-donations: uint,
    total-withdrawals: uint,
    uptime-days: uint
  }
)

;; Read-only functions
(define-read-only (get-library (library-id uint))
  (map-get? libraries { library-id: library-id })
)

(define-read-only (get-library-coordinates (library-id uint))
  (map-get? library-coordinates { library-id: library-id })
)

(define-read-only (get-library-stats (library-id uint))
  (map-get? library-stats { library-id: library-id })
)

(define-read-only (get-library-counter)
  (ok (var-get library-counter))
)

(define-read-only (get-total-books)
  (ok (var-get total-books))
)

(define-read-only (is-library-operator (library-id uint) (operator principal))
  (default-to false 
    (get registered (map-get? operator-libraries { operator: operator, library-id: library-id }))
  )
)

(define-read-only (get-library-capacity-percentage (library-id uint))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
    (book-count (get book-count library))
    (capacity (get capacity library))
  )
    (if (is-eq capacity u0)
      (ok u0)
      (ok (* (/ (* book-count u100) capacity) u1))
    )
  )
)

(define-read-only (is-library-active (library-id uint))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (ok (get active library))
  )
)

;; Public functions
(define-public (register-library 
  (address (string-ascii 256))
  (latitude int)
  (longitude int)
  (region (string-ascii 100))
  (capacity uint)
)
  (let (
    (new-library-id (+ (var-get library-counter) u1))
  )
    (asserts! (> capacity u0) err-invalid-input)
    (asserts! (> (len address) u0) err-invalid-input)
    
    (map-set libraries
      { library-id: new-library-id }
      {
        address: address,
        operator: tx-sender,
        book-count: u0,
        capacity: capacity,
        condition-score: u100,
        engagement-score: u0,
        active: true,
        registered-at: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    
    (map-set library-coordinates
      { library-id: new-library-id }
      {
        latitude: latitude,
        longitude: longitude,
        region: region
      }
    )
    
    (map-set operator-libraries
      { operator: tx-sender, library-id: new-library-id }
      { registered: true }
    )
    
    (map-set library-stats
      { library-id: new-library-id }
      {
        total-visits: u0,
        total-donations: u0,
        total-withdrawals: u0,
        uptime-days: u0
      }
    )
    
    (var-set library-counter new-library-id)
    (ok new-library-id)
  )
)

(define-public (update-book-count (library-id uint) (new-count uint))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (asserts! (is-library-operator library-id tx-sender) err-unauthorized)
    (asserts! (get active library) err-invalid-input)
    (asserts! (<= new-count (get capacity library)) err-invalid-input)
    
    (var-set total-books 
      (+ (- (var-get total-books) (get book-count library)) new-count)
    )
    
    (map-set libraries
      { library-id: library-id }
      (merge library {
        book-count: new-count,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (update-condition-score (library-id uint) (score uint))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (asserts! (is-library-operator library-id tx-sender) err-unauthorized)
    (asserts! (<= score u100) err-invalid-input)
    
    (map-set libraries
      { library-id: library-id }
      (merge library {
        condition-score: score,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (increment-engagement (library-id uint) (points uint))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (asserts! (get active library) err-invalid-input)
    
    (map-set libraries
      { library-id: library-id }
      (merge library {
        engagement-score: (+ (get engagement-score library) points),
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (record-visit (library-id uint))
  (let (
    (stats (unwrap! (get-library-stats library-id) err-not-found))
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (asserts! (get active library) err-invalid-input)
    
    (map-set library-stats
      { library-id: library-id }
      (merge stats {
        total-visits: (+ (get total-visits stats) u1)
      })
    )
    (ok true)
  )
)

(define-public (toggle-library-status (library-id uint))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (asserts! (is-library-operator library-id tx-sender) err-unauthorized)
    
    (map-set libraries
      { library-id: library-id }
      (merge library {
        active: (not (get active library)),
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (transfer-operator (library-id uint) (new-operator principal))
  (let (
    (library (unwrap! (get-library library-id) err-not-found))
  )
    (asserts! (is-library-operator library-id tx-sender) err-unauthorized)
    
    (map-delete operator-libraries { operator: tx-sender, library-id: library-id })
    
    (map-set operator-libraries
      { operator: new-operator, library-id: library-id }
      { registered: true }
    )
    
    (map-set libraries
      { library-id: library-id }
      (merge library {
        operator: new-operator,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

;; title: library-box-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

