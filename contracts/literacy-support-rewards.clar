;; literacy-support-rewards
;; Token incentives for book donors, library builders, and volunteers curating collections

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-already-claimed (err u402))
(define-constant err-invalid-input (err u403))
(define-constant err-insufficient-balance (err u404))
(define-constant err-unauthorized (err u405))

;; Reward amounts
(define-constant reward-book-donation u10)
(define-constant reward-library-builder u100)
(define-constant reward-maintenance u25)
(define-constant reward-curator-monthly u50)
(define-constant reward-milestone-bonus u200)

;; Data Variables
(define-data-var total-rewards-distributed uint u0)
(define-data-var reward-pool uint u10000)

;; Data Maps
(define-map user-rewards
  { user: principal }
  {
    total-earned: uint,
    donation-rewards: uint,
    builder-rewards: uint,
    maintenance-rewards: uint,
    curator-rewards: uint,
    bonus-rewards: uint,
    last-claim: uint
  }
)

(define-map donation-claims
  { user: principal, library-id: uint, donation-id: uint }
  { claimed: bool, timestamp: uint, amount: uint }
)

(define-map builder-registrations
  { user: principal, library-id: uint }
  { registered: bool, reward-claimed: bool, registration-date: uint }
)

(define-map curator-assignments
  { user: principal, library-id: uint }
  {
    active: bool,
    start-date: uint,
    last-reward-claim: uint,
    total-months: uint
  }
)

(define-map milestone-achievements
  { milestone-id: uint }
  {
    user: principal,
    milestone-type: (string-ascii 100),
    description: (string-ascii 200),
    achieved-at: uint,
    reward-amount: uint,
    claimed: bool
  }
)

(define-map community-contributions
  { user: principal }
  {
    books-donated: uint,
    libraries-built: uint,
    maintenance-tasks: uint,
    curation-months: uint,
    reputation-score: uint
  }
)

(define-data-var milestone-counter uint u0)
(define-data-var donation-counter uint u0)

;; Read-only functions
(define-read-only (get-user-rewards (user principal))
  (map-get? user-rewards { user: user })
)

(define-read-only (get-donation-claim (user principal) (library-id uint) (donation-id uint))
  (map-get? donation-claims { user: user, library-id: library-id, donation-id: donation-id })
)

(define-read-only (get-builder-registration (user principal) (library-id uint))
  (map-get? builder-registrations { user: user, library-id: library-id })
)

(define-read-only (get-curator-assignment (user principal) (library-id uint))
  (map-get? curator-assignments { user: user, library-id: library-id })
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestone-achievements { milestone-id: milestone-id })
)

(define-read-only (get-community-contributions (user principal))
  (map-get? community-contributions { user: user })
)

(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

(define-read-only (get-reward-pool)
  (ok (var-get reward-pool))
)

(define-read-only (calculate-reputation-score (user principal))
  (let (
    (contributions (default-to
      { books-donated: u0, libraries-built: u0, maintenance-tasks: u0, curation-months: u0, reputation-score: u0 }
      (get-community-contributions user)
    ))
  )
    (ok (+ 
      (* (get books-donated contributions) u1)
      (* (get libraries-built contributions) u10)
      (* (get maintenance-tasks contributions) u3)
      (* (get curation-months contributions) u5)
    ))
  )
)

;; Public functions
(define-public (claim-donation-reward (library-id uint) (books-count uint))
  (let (
    (donation-id (+ (var-get donation-counter) u1))
    (reward-amount (* books-count reward-book-donation))
  )
    (asserts! (> books-count u0) err-invalid-input)
    (asserts! (>= (var-get reward-pool) reward-amount) err-insufficient-balance)
    
    (map-set donation-claims
      { user: tx-sender, library-id: library-id, donation-id: donation-id }
      { claimed: true, timestamp: stacks-block-height, amount: reward-amount }
    )
    
    (let (
      (current-rewards (default-to
        { total-earned: u0, donation-rewards: u0, builder-rewards: u0, maintenance-rewards: u0, curator-rewards: u0, bonus-rewards: u0, last-claim: u0 }
        (get-user-rewards tx-sender)
      ))
    )
      (map-set user-rewards
        { user: tx-sender }
        (merge current-rewards {
          total-earned: (+ (get total-earned current-rewards) reward-amount),
          donation-rewards: (+ (get donation-rewards current-rewards) reward-amount),
          last-claim: stacks-block-height
        })
      )
    )
    
    (let (
      (contributions (default-to
        { books-donated: u0, libraries-built: u0, maintenance-tasks: u0, curation-months: u0, reputation-score: u0 }
        (get-community-contributions tx-sender)
      ))
    )
      (map-set community-contributions
        { user: tx-sender }
        (merge contributions {
          books-donated: (+ (get books-donated contributions) books-count)
        })
      )
    )
    
    (var-set reward-pool (- (var-get reward-pool) reward-amount))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (var-set donation-counter donation-id)
    (ok reward-amount)
  )
)

(define-public (register-builder (library-id uint))
  (begin
    (asserts! (is-none (get-builder-registration tx-sender library-id)) err-already-claimed)
    
    (map-set builder-registrations
      { user: tx-sender, library-id: library-id }
      { registered: true, reward-claimed: false, registration-date: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (claim-builder-reward (library-id uint))
  (let (
    (registration (unwrap! (get-builder-registration tx-sender library-id) err-not-found))
  )
    (asserts! (get registered registration) err-invalid-input)
    (asserts! (not (get reward-claimed registration)) err-already-claimed)
    (asserts! (>= (var-get reward-pool) reward-library-builder) err-insufficient-balance)
    
    (map-set builder-registrations
      { user: tx-sender, library-id: library-id }
      (merge registration { reward-claimed: true })
    )
    
    (let (
      (current-rewards (default-to
        { total-earned: u0, donation-rewards: u0, builder-rewards: u0, maintenance-rewards: u0, curator-rewards: u0, bonus-rewards: u0, last-claim: u0 }
        (get-user-rewards tx-sender)
      ))
    )
      (map-set user-rewards
        { user: tx-sender }
        (merge current-rewards {
          total-earned: (+ (get total-earned current-rewards) reward-library-builder),
          builder-rewards: (+ (get builder-rewards current-rewards) reward-library-builder),
          last-claim: stacks-block-height
        })
      )
    )
    
    (let (
      (contributions (default-to
        { books-donated: u0, libraries-built: u0, maintenance-tasks: u0, curation-months: u0, reputation-score: u0 }
        (get-community-contributions tx-sender)
      ))
    )
      (map-set community-contributions
        { user: tx-sender }
        (merge contributions {
          libraries-built: (+ (get libraries-built contributions) u1)
        })
      )
    )
    
    (var-set reward-pool (- (var-get reward-pool) reward-library-builder))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-library-builder))
    (ok reward-library-builder)
  )
)

(define-public (claim-maintenance-reward (library-id uint) (tasks-completed uint))
  (let (
    (reward-amount (* tasks-completed reward-maintenance))
  )
    (asserts! (> tasks-completed u0) err-invalid-input)
    (asserts! (>= (var-get reward-pool) reward-amount) err-insufficient-balance)
    
    (let (
      (current-rewards (default-to
        { total-earned: u0, donation-rewards: u0, builder-rewards: u0, maintenance-rewards: u0, curator-rewards: u0, bonus-rewards: u0, last-claim: u0 }
        (get-user-rewards tx-sender)
      ))
    )
      (map-set user-rewards
        { user: tx-sender }
        (merge current-rewards {
          total-earned: (+ (get total-earned current-rewards) reward-amount),
          maintenance-rewards: (+ (get maintenance-rewards current-rewards) reward-amount),
          last-claim: stacks-block-height
        })
      )
    )
    
    (let (
      (contributions (default-to
        { books-donated: u0, libraries-built: u0, maintenance-tasks: u0, curation-months: u0, reputation-score: u0 }
        (get-community-contributions tx-sender)
      ))
    )
      (map-set community-contributions
        { user: tx-sender }
        (merge contributions {
          maintenance-tasks: (+ (get maintenance-tasks contributions) tasks-completed)
        })
      )
    )
    
    (var-set reward-pool (- (var-get reward-pool) reward-amount))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (ok reward-amount)
  )
)

(define-public (assign-curator (library-id uint))
  (begin
    (map-set curator-assignments
      { user: tx-sender, library-id: library-id }
      {
        active: true,
        start-date: stacks-block-height,
        last-reward-claim: stacks-block-height,
        total-months: u0
      }
    )
    (ok true)
  )
)

(define-public (claim-curator-reward (library-id uint))
  (let (
    (assignment (unwrap! (get-curator-assignment tx-sender library-id) err-not-found))
  )
    (asserts! (get active assignment) err-invalid-input)
    (asserts! (>= (var-get reward-pool) reward-curator-monthly) err-insufficient-balance)
    
    (map-set curator-assignments
      { user: tx-sender, library-id: library-id }
      (merge assignment {
        last-reward-claim: stacks-block-height,
        total-months: (+ (get total-months assignment) u1)
      })
    )
    
    (let (
      (current-rewards (default-to
        { total-earned: u0, donation-rewards: u0, builder-rewards: u0, maintenance-rewards: u0, curator-rewards: u0, bonus-rewards: u0, last-claim: u0 }
        (get-user-rewards tx-sender)
      ))
    )
      (map-set user-rewards
        { user: tx-sender }
        (merge current-rewards {
          total-earned: (+ (get total-earned current-rewards) reward-curator-monthly),
          curator-rewards: (+ (get curator-rewards current-rewards) reward-curator-monthly),
          last-claim: stacks-block-height
        })
      )
    )
    
    (var-set reward-pool (- (var-get reward-pool) reward-curator-monthly))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-curator-monthly))
    (ok reward-curator-monthly)
  )
)

(define-public (award-milestone (user principal) (milestone-type (string-ascii 100)) (description (string-ascii 200)))
  (let (
    (new-milestone-id (+ (var-get milestone-counter) u1))
  )
    (map-set milestone-achievements
      { milestone-id: new-milestone-id }
      {
        user: user,
        milestone-type: milestone-type,
        description: description,
        achieved-at: stacks-block-height,
        reward-amount: reward-milestone-bonus,
        claimed: false
      }
    )
    
    (var-set milestone-counter new-milestone-id)
    (ok new-milestone-id)
  )
)

(define-public (claim-milestone-reward (milestone-id uint))
  (let (
    (milestone (unwrap! (get-milestone milestone-id) err-not-found))
  )
    (asserts! (is-eq (get user milestone) tx-sender) err-unauthorized)
    (asserts! (not (get claimed milestone)) err-already-claimed)
    (asserts! (>= (var-get reward-pool) (get reward-amount milestone)) err-insufficient-balance)
    
    (map-set milestone-achievements
      { milestone-id: milestone-id }
      (merge milestone { claimed: true })
    )
    
    (let (
      (current-rewards (default-to
        { total-earned: u0, donation-rewards: u0, builder-rewards: u0, maintenance-rewards: u0, curator-rewards: u0, bonus-rewards: u0, last-claim: u0 }
        (get-user-rewards tx-sender)
      ))
      (reward-amount (get reward-amount milestone))
    )
      (map-set user-rewards
        { user: tx-sender }
        (merge current-rewards {
          total-earned: (+ (get total-earned current-rewards) reward-amount),
          bonus-rewards: (+ (get bonus-rewards current-rewards) reward-amount),
          last-claim: stacks-block-height
        })
      )
    )
    
    (var-set reward-pool (- (var-get reward-pool) (get reward-amount milestone)))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) (get reward-amount milestone)))
    (ok (get reward-amount milestone))
  )
)

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-input)
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok true)
  )
)

;; title: literacy-support-rewards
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

