;; weatherproofing-maintenance
;; Monitor structural integrity, water damage, and coordinate repairs and upgrades

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-input (err u303))
(define-constant err-unauthorized (err u304))
(define-constant err-invalid-status (err u305))

;; Severity levels
(define-constant severity-low u1)
(define-constant severity-medium u2)
(define-constant severity-high u3)
(define-constant severity-critical u4)

;; Data Variables
(define-data-var issue-counter uint u0)
(define-data-var repair-counter uint u0)
(define-data-var inspection-counter uint u0)

;; Data Maps
(define-map maintenance-issues
  { issue-id: uint }
  {
    library-id: uint,
    issue-type: (string-ascii 100),
    description: (string-ascii 500),
    severity: uint,
    reported-by: principal,
    reported-at: uint,
    status: (string-ascii 20),
    resolved-at: (optional uint)
  }
)

(define-map structural-assessments
  { library-id: uint, assessment-id: uint }
  {
    inspector: principal,
    integrity-score: uint,
    water-damage-level: uint,
    roof-condition: uint,
    door-condition: uint,
    shelf-condition: uint,
    overall-score: uint,
    timestamp: uint,
    notes: (string-ascii 500)
  }
)

(define-map repair-history
  { repair-id: uint }
  {
    issue-id: uint,
    library-id: uint,
    repair-type: (string-ascii 100),
    performed-by: principal,
    cost: uint,
    completed-at: uint,
    quality-rating: uint
  }
)

(define-map library-maintenance-status
  { library-id: uint }
  {
    last-inspection: uint,
    open-issues: uint,
    total-repairs: uint,
    maintenance-score: uint,
    needs-attention: bool
  }
)

(define-map upgrade-proposals
  { proposal-id: uint }
  {
    library-id: uint,
    upgrade-type: (string-ascii 100),
    description: (string-ascii 500),
    estimated-cost: uint,
    proposed-by: principal,
    status: (string-ascii 20),
    votes: uint
  }
)

(define-data-var proposal-counter uint u0)

;; Read-only functions
(define-read-only (get-issue (issue-id uint))
  (map-get? maintenance-issues { issue-id: issue-id })
)

(define-read-only (get-structural-assessment (library-id uint) (assessment-id uint))
  (map-get? structural-assessments { library-id: library-id, assessment-id: assessment-id })
)

(define-read-only (get-repair (repair-id uint))
  (map-get? repair-history { repair-id: repair-id })
)

(define-read-only (get-library-maintenance-status (library-id uint))
  (map-get? library-maintenance-status { library-id: library-id })
)

(define-read-only (get-upgrade-proposal (proposal-id uint))
  (map-get? upgrade-proposals { proposal-id: proposal-id })
)

(define-read-only (get-issue-counter)
  (ok (var-get issue-counter))
)

(define-read-only (get-repair-counter)
  (ok (var-get repair-counter))
)

(define-read-only (calculate-maintenance-priority (library-id uint))
  (let (
    (status (unwrap! (get-library-maintenance-status library-id) err-not-found))
    (open-issues (get open-issues status))
    (maintenance-score (get maintenance-score status))
  )
    (ok (* open-issues (- u100 maintenance-score)))
  )
)

;; Public functions
(define-public (report-issue 
  (library-id uint)
  (issue-type (string-ascii 100))
  (description (string-ascii 500))
  (severity uint)
)
  (let (
    (new-issue-id (+ (var-get issue-counter) u1))
  )
    (asserts! (and (>= severity severity-low) (<= severity severity-critical)) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    
    (map-set maintenance-issues
      { issue-id: new-issue-id }
      {
        library-id: library-id,
        issue-type: issue-type,
        description: description,
        severity: severity,
        reported-by: tx-sender,
        reported-at: stacks-block-height,
        status: "open",
        resolved-at: none
      }
    )
    
    (let (
      (current-status (default-to
        { last-inspection: u0, open-issues: u0, total-repairs: u0, maintenance-score: u100, needs-attention: false }
        (get-library-maintenance-status library-id)
      ))
    )
      (map-set library-maintenance-status
        { library-id: library-id }
        (merge current-status {
          open-issues: (+ (get open-issues current-status) u1),
          needs-attention: true
        })
      )
    )
    
    (var-set issue-counter new-issue-id)
    (ok new-issue-id)
  )
)

(define-public (conduct-inspection
  (library-id uint)
  (integrity-score uint)
  (water-damage-level uint)
  (roof-condition uint)
  (door-condition uint)
  (shelf-condition uint)
  (notes (string-ascii 500))
)
  (let (
    (new-assessment-id (+ (var-get inspection-counter) u1))
  )
    (asserts! (<= integrity-score u100) err-invalid-input)
    (asserts! (<= water-damage-level u100) err-invalid-input)
    (asserts! (<= roof-condition u100) err-invalid-input)
    
    (let (
      (overall-score (/ (+ integrity-score roof-condition door-condition shelf-condition) u4))
    )
      (map-set structural-assessments
        { library-id: library-id, assessment-id: new-assessment-id }
        {
          inspector: tx-sender,
          integrity-score: integrity-score,
          water-damage-level: water-damage-level,
          roof-condition: roof-condition,
          door-condition: door-condition,
          shelf-condition: shelf-condition,
          overall-score: overall-score,
          timestamp: stacks-block-height,
          notes: notes
        }
      )
      
      (let (
        (current-status (default-to
          { last-inspection: u0, open-issues: u0, total-repairs: u0, maintenance-score: u100, needs-attention: false }
          (get-library-maintenance-status library-id)
        ))
      )
        (map-set library-maintenance-status
          { library-id: library-id }
          (merge current-status {
            last-inspection: stacks-block-height,
            maintenance-score: overall-score
          })
        )
      )
      
      (var-set inspection-counter new-assessment-id)
      (ok new-assessment-id)
    )
  )
)

(define-public (record-repair
  (issue-id uint)
  (library-id uint)
  (repair-type (string-ascii 100))
  (cost uint)
  (quality-rating uint)
)
  (let (
    (issue (unwrap! (get-issue issue-id) err-not-found))
    (new-repair-id (+ (var-get repair-counter) u1))
  )
    (asserts! (is-eq (get library-id issue) library-id) err-invalid-input)
    (asserts! (<= quality-rating u100) err-invalid-input)
    
    (map-set repair-history
      { repair-id: new-repair-id }
      {
        issue-id: issue-id,
        library-id: library-id,
        repair-type: repair-type,
        performed-by: tx-sender,
        cost: cost,
        completed-at: stacks-block-height,
        quality-rating: quality-rating
      }
    )
    
    (map-set maintenance-issues
      { issue-id: issue-id }
      (merge issue {
        status: "resolved",
        resolved-at: (some stacks-block-height)
      })
    )
    
    (let (
      (current-status (unwrap! (get-library-maintenance-status library-id) err-not-found))
      (open-issues (get open-issues current-status))
    )
      (map-set library-maintenance-status
        { library-id: library-id }
        (merge current-status {
          open-issues: (if (> open-issues u0) (- open-issues u1) u0),
          total-repairs: (+ (get total-repairs current-status) u1),
          needs-attention: (> (- open-issues u1) u0)
        })
      )
    )
    
    (var-set repair-counter new-repair-id)
    (ok new-repair-id)
  )
)

(define-public (update-issue-status (issue-id uint) (new-status (string-ascii 20)))
  (let (
    (issue (unwrap! (get-issue issue-id) err-not-found))
  )
    (asserts! (is-eq (get reported-by issue) tx-sender) err-unauthorized)
    
    (map-set maintenance-issues
      { issue-id: issue-id }
      (merge issue { status: new-status })
    )
    (ok true)
  )
)

(define-public (propose-upgrade
  (library-id uint)
  (upgrade-type (string-ascii 100))
  (description (string-ascii 500))
  (estimated-cost uint)
)
  (let (
    (new-proposal-id (+ (var-get proposal-counter) u1))
  )
    (map-set upgrade-proposals
      { proposal-id: new-proposal-id }
      {
        library-id: library-id,
        upgrade-type: upgrade-type,
        description: description,
        estimated-cost: estimated-cost,
        proposed-by: tx-sender,
        status: "pending",
        votes: u0
      }
    )
    
    (var-set proposal-counter new-proposal-id)
    (ok new-proposal-id)
  )
)

(define-public (vote-upgrade-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (get-upgrade-proposal proposal-id) err-not-found))
  )
    (map-set upgrade-proposals
      { proposal-id: proposal-id }
      (merge proposal {
        votes: (+ (get votes proposal) u1)
      })
    )
    (ok true)
  )
)

(define-public (approve-upgrade-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (get-upgrade-proposal proposal-id) err-not-found))
  )
    (asserts! (>= (get votes proposal) u3) err-invalid-input)
    
    (map-set upgrade-proposals
      { proposal-id: proposal-id }
      (merge proposal { status: "approved" })
    )
    (ok true)
  )
)

;; title: weatherproofing-maintenance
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

