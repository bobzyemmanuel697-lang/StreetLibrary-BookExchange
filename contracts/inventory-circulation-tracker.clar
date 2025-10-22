;; inventory-circulation-tracker
;; Track book additions and removals, identify popular genres, and coordinate restocking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-insufficient-inventory (err u205))

;; Data Variables
(define-data-var book-counter uint u0)
(define-data-var total-circulation uint u0)

;; Data Maps
(define-map books
  { book-id: uint }
  {
    title: (string-ascii 200),
    author: (string-ascii 100),
    genre: (string-ascii 50),
    library-id: uint,
    added-by: principal,
    added-at: uint,
    status: (string-ascii 20),
    circulation-count: uint
  }
)

(define-map library-inventory
  { library-id: uint, genre: (string-ascii 50) }
  { book-count: uint }
)

(define-map genre-statistics
  { genre: (string-ascii 50) }
  {
    total-books: uint,
    total-circulations: uint,
    popularity-score: uint
  }
)

(define-map book-movements
  { movement-id: uint }
  {
    book-id: uint,
    library-id: uint,
    movement-type: (string-ascii 20),
    actor: principal,
    timestamp: uint
  }
)

(define-map library-restocking-alerts
  { library-id: uint }
  {
    low-stock: bool,
    last-alert: uint,
    threshold: uint
  }
)

(define-data-var movement-counter uint u0)

;; Read-only functions
(define-read-only (get-book (book-id uint))
  (map-get? books { book-id: book-id })
)

(define-read-only (get-library-inventory-by-genre (library-id uint) (genre (string-ascii 50)))
  (default-to { book-count: u0 }
    (map-get? library-inventory { library-id: library-id, genre: genre })
  )
)

(define-read-only (get-genre-statistics (genre (string-ascii 50)))
  (map-get? genre-statistics { genre: genre })
)

(define-read-only (get-book-counter)
  (ok (var-get book-counter))
)

(define-read-only (get-total-circulation)
  (ok (var-get total-circulation))
)

(define-read-only (get-restocking-alert (library-id uint))
  (map-get? library-restocking-alerts { library-id: library-id })
)

(define-read-only (get-movement (movement-id uint))
  (map-get? book-movements { movement-id: movement-id })
)

(define-read-only (calculate-genre-popularity (genre (string-ascii 50)))
  (let (
    (stats (unwrap! (get-genre-statistics genre) err-not-found))
    (total-books (get total-books stats))
    (total-circs (get total-circulations stats))
  )
    (if (is-eq total-books u0)
      (ok u0)
      (ok (/ (* total-circs u100) total-books))
    )
  )
)

;; Public functions
(define-public (add-book 
  (library-id uint)
  (title (string-ascii 200))
  (author (string-ascii 100))
  (genre (string-ascii 50))
)
  (let (
    (new-book-id (+ (var-get book-counter) u1))
    (new-movement-id (+ (var-get movement-counter) u1))
  )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len genre) u0) err-invalid-input)
    
    (map-set books
      { book-id: new-book-id }
      {
        title: title,
        author: author,
        genre: genre,
        library-id: library-id,
        added-by: tx-sender,
        added-at: stacks-block-height,
        status: "available",
        circulation-count: u0
      }
    )
    
    (let (
      (current-inventory (get book-count (get-library-inventory-by-genre library-id genre)))
    )
      (map-set library-inventory
        { library-id: library-id, genre: genre }
        { book-count: (+ current-inventory u1) }
      )
    )
    
    (let (
      (current-stats (default-to 
        { total-books: u0, total-circulations: u0, popularity-score: u0 }
        (get-genre-statistics genre)
      ))
    )
      (map-set genre-statistics
        { genre: genre }
        {
          total-books: (+ (get total-books current-stats) u1),
          total-circulations: (get total-circulations current-stats),
          popularity-score: (get popularity-score current-stats)
        }
      )
    )
    
    (map-set book-movements
      { movement-id: new-movement-id }
      {
        book-id: new-book-id,
        library-id: library-id,
        movement-type: "addition",
        actor: tx-sender,
        timestamp: stacks-block-height
      }
    )
    
    (var-set book-counter new-book-id)
    (var-set movement-counter new-movement-id)
    (ok new-book-id)
  )
)

(define-public (remove-book (book-id uint) (library-id uint))
  (let (
    (book (unwrap! (get-book book-id) err-not-found))
    (new-movement-id (+ (var-get movement-counter) u1))
  )
    (asserts! (is-eq (get library-id book) library-id) err-invalid-input)
    (asserts! (is-eq (get status book) "available") err-invalid-input)
    
    (map-set books
      { book-id: book-id }
      (merge book {
        status: "removed",
        circulation-count: (+ (get circulation-count book) u1)
      })
    )
    
    (let (
      (genre (get genre book))
      (current-inventory (get book-count (get-library-inventory-by-genre library-id genre)))
    )
      (asserts! (> current-inventory u0) err-insufficient-inventory)
      (map-set library-inventory
        { library-id: library-id, genre: genre }
        { book-count: (- current-inventory u1) }
      )
    )
    
    (let (
      (genre (get genre book))
      (current-stats (unwrap! (get-genre-statistics genre) err-not-found))
    )
      (map-set genre-statistics
        { genre: genre }
        (merge current-stats {
          total-circulations: (+ (get total-circulations current-stats) u1)
        })
      )
    )
    
    (map-set book-movements
      { movement-id: new-movement-id }
      {
        book-id: book-id,
        library-id: library-id,
        movement-type: "removal",
        actor: tx-sender,
        timestamp: stacks-block-height
      }
    )
    
    (var-set movement-counter new-movement-id)
    (var-set total-circulation (+ (var-get total-circulation) u1))
    (ok true)
  )
)

(define-public (update-book-status (book-id uint) (new-status (string-ascii 20)))
  (let (
    (book (unwrap! (get-book book-id) err-not-found))
  )
    (asserts! (is-eq (get added-by book) tx-sender) err-unauthorized)
    
    (map-set books
      { book-id: book-id }
      (merge book { status: new-status })
    )
    (ok true)
  )
)

(define-public (set-restocking-alert (library-id uint) (threshold uint))
  (begin
    (map-set library-restocking-alerts
      { library-id: library-id }
      {
        low-stock: false,
        last-alert: stacks-block-height,
        threshold: threshold
      }
    )
    (ok true)
  )
)

(define-public (trigger-restocking-alert (library-id uint))
  (let (
    (alert (unwrap! (get-restocking-alert library-id) err-not-found))
  )
    (map-set library-restocking-alerts
      { library-id: library-id }
      (merge alert {
        low-stock: true,
        last-alert: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (update-genre-popularity (genre (string-ascii 50)))
  (let (
    (stats (unwrap! (get-genre-statistics genre) err-not-found))
    (total-books (get total-books stats))
    (total-circs (get total-circulations stats))
  )
    (let (
      (popularity (if (is-eq total-books u0) 
        u0 
        (/ (* total-circs u100) total-books)
      ))
    )
      (map-set genre-statistics
        { genre: genre }
        (merge stats { popularity-score: popularity })
      )
      (ok popularity)
    )
  )
)

(define-public (batch-add-books 
  (library-id uint)
  (titles (list 5 (string-ascii 200)))
  (genres (list 5 (string-ascii 50)))
)
  (begin
    (asserts! (is-eq (len titles) (len genres)) err-invalid-input)
    (ok true)
  )
)

;; title: inventory-circulation-tracker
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

