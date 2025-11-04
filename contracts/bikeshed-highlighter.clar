;; Bikeshed-Highlighter Contract
;; Syntax-highlights arguments about colors and styling preferences

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-color (err u204))
(define-constant err-debate-closed (err u205))
(define-constant err-invalid-vote (err u206))

;; Data Variables
(define-data-var debate-nonce uint u0)
(define-data-var total-debates uint u0)
(define-data-var total-votes uint u0)
(define-data-var total-resolved-debates uint u0)

;; Debate Status
(define-constant status-open u1)
(define-constant status-closed u2)
(define-constant status-resolved u3)

;; Color Categories
(define-constant category-primary u1)
(define-constant category-secondary u2)
(define-constant category-accent u3)
(define-constant category-background u4)
(define-constant category-text u5)

;; Data Maps
(define-map debates
  { debate-id: uint }
  {
    creator: principal,
    title: (string-utf8 256),
    description: (string-utf8 512),
    status: uint,
    category: uint,
    created-at: uint,
    closed-at: (optional uint),
    total-participants: uint,
    total-votes-count: uint
  }
)

(define-map color-options
  { debate-id: uint, option-id: uint }
  {
    color-hex: (string-ascii 7),
    color-name: (string-utf8 50),
    proposer: principal,
    vote-count: uint,
    description: (string-utf8 256)
  }
)

(define-map debate-option-count
  { debate-id: uint }
  { count: uint }
)

(define-map votes
  { debate-id: uint, voter: principal }
  {
    option-id: uint,
    voted-at: uint,
    comment: (optional (string-utf8 256))
  }
)

(define-map user-debate-participation
  { user: principal }
  {
    debates-created: uint,
    debates-voted: uint,
    options-proposed: uint
  }
)

(define-map debate-resolution
  { debate-id: uint }
  {
    winning-option: uint,
    resolved-by: principal,
    resolved-at: uint,
    final-vote-count: uint
  }
)

(define-map highlighted-arguments
  { debate-id: uint, argument-id: uint }
  {
    author: principal,
    argument-text: (string-utf8 512),
    supporting-option: uint,
    highlight-level: uint,
    upvotes: uint
  }
)

;; Private Functions
(define-private (increment-debate-nonce)
  (let ((current-nonce (var-get debate-nonce)))
    (var-set debate-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (is-debate-creator (debate-id uint) (user principal))
  (match (map-get? debates { debate-id: debate-id })
    debate-data (is-eq (get creator debate-data) user)
    false
  )
)

(define-private (is-debate-open (debate-id uint))
  (match (map-get? debates { debate-id: debate-id })
    debate-data (is-eq (get status debate-data) status-open)
    false
  )
)

(define-private (get-option-count (debate-id uint))
  (get count (default-to { count: u0 } (map-get? debate-option-count { debate-id: debate-id })))
)

(define-private (get-user-participation (user principal))
  (default-to
    { debates-created: u0, debates-voted: u0, options-proposed: u0 }
    (map-get? user-debate-participation { user: user })
  )
)

;; Read-Only Functions
(define-read-only (get-debate (debate-id uint))
  (ok (map-get? debates { debate-id: debate-id }))
)

(define-read-only (get-color-option (debate-id uint) (option-id uint))
  (ok (map-get? color-options { debate-id: debate-id, option-id: option-id }))
)

(define-read-only (get-vote (debate-id uint) (voter principal))
  (ok (map-get? votes { debate-id: debate-id, voter: voter }))
)

(define-read-only (get-debate-resolution (debate-id uint))
  (ok (map-get? debate-resolution { debate-id: debate-id }))
)

(define-read-only (get-highlighted-argument (debate-id uint) (argument-id uint))
  (ok (map-get? highlighted-arguments { debate-id: debate-id, argument-id: argument-id }))
)

(define-read-only (get-user-stats (user principal))
  (ok (get-user-participation user))
)

(define-read-only (get-total-stats)
  (ok {
    total-debates: (var-get total-debates),
    total-votes: (var-get total-votes),
    total-resolved: (var-get total-resolved-debates),
    current-nonce: (var-get debate-nonce)
  })
)

(define-read-only (has-voted (debate-id uint) (voter principal))
  (ok (is-some (map-get? votes { debate-id: debate-id, voter: voter })))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Public Functions
(define-public (create-debate (title (string-utf8 256)) (description (string-utf8 512)) (category uint))
  (let
    (
      (new-id (increment-debate-nonce))
      (user-stats (get-user-participation tx-sender))
    )
    (asserts! (and (>= category u1) (<= category u5)) err-invalid-color)
    (map-set debates
      { debate-id: new-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        status: status-open,
        category: category,
        created-at: burn-block-height,
        closed-at: none,
        total-participants: u0,
        total-votes-count: u0
      }
    )
    (map-set user-debate-participation
      { user: tx-sender }
      (merge user-stats { debates-created: (+ (get debates-created user-stats) u1) })
    )
    (var-set total-debates (+ (var-get total-debates) u1))
    (ok new-id)
  )
)

(define-public (add-color-option (debate-id uint) (color-hex (string-ascii 7)) (color-name (string-utf8 50)) (description (string-utf8 256)))
  (let
    (
      (debate-data (unwrap! (map-get? debates { debate-id: debate-id }) err-not-found))
      (current-count (get-option-count debate-id))
      (user-stats (get-user-participation tx-sender))
    )
    (asserts! (is-debate-open debate-id) err-debate-closed)
    (map-set color-options
      { debate-id: debate-id, option-id: current-count }
      {
        color-hex: color-hex,
        color-name: color-name,
        proposer: tx-sender,
        vote-count: u0,
        description: description
      }
    )
    (map-set debate-option-count
      { debate-id: debate-id }
      { count: (+ current-count u1) }
    )
    (map-set user-debate-participation
      { user: tx-sender }
      (merge user-stats { options-proposed: (+ (get options-proposed user-stats) u1) })
    )
    (ok current-count)
  )
)

(define-public (vote-for-option (debate-id uint) (option-id uint) (comment (optional (string-utf8 256))))
  (let
    (
      (debate-data (unwrap! (map-get? debates { debate-id: debate-id }) err-not-found))
      (option-data (unwrap! (map-get? color-options { debate-id: debate-id, option-id: option-id }) err-not-found))
      (user-stats (get-user-participation tx-sender))
      (existing-vote (map-get? votes { debate-id: debate-id, voter: tx-sender }))
    )
    (asserts! (is-debate-open debate-id) err-debate-closed)
    (asserts! (is-none existing-vote) err-already-exists)
    (map-set votes
      { debate-id: debate-id, voter: tx-sender }
      {
        option-id: option-id,
        voted-at: burn-block-height,
        comment: comment
      }
    )
    (map-set color-options
      { debate-id: debate-id, option-id: option-id }
      (merge option-data { vote-count: (+ (get vote-count option-data) u1) })
    )
    (map-set debates
      { debate-id: debate-id }
      (merge debate-data {
        total-participants: (+ (get total-participants debate-data) u1),
        total-votes-count: (+ (get total-votes-count debate-data) u1)
      })
    )
    (map-set user-debate-participation
      { user: tx-sender }
      (merge user-stats { debates-voted: (+ (get debates-voted user-stats) u1) })
    )
    (var-set total-votes (+ (var-get total-votes) u1))
    (ok true)
  )
)

(define-public (close-debate (debate-id uint))
  (let
    (
      (debate-data (unwrap! (map-get? debates { debate-id: debate-id }) err-not-found))
    )
    (asserts! (is-debate-creator debate-id tx-sender) err-unauthorized)
    (asserts! (is-debate-open debate-id) err-debate-closed)
    (map-set debates
      { debate-id: debate-id }
      (merge debate-data {
        status: status-closed,
        closed-at: (some burn-block-height)
      })
    )
    (ok true)
  )
)

(define-public (resolve-debate (debate-id uint) (winning-option uint))
  (let
    (
      (debate-data (unwrap! (map-get? debates { debate-id: debate-id }) err-not-found))
      (option-data (unwrap! (map-get? color-options { debate-id: debate-id, option-id: winning-option }) err-not-found))
    )
    (asserts! (is-debate-creator debate-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status debate-data) status-closed) err-invalid-vote)
    (map-set debate-resolution
      { debate-id: debate-id }
      {
        winning-option: winning-option,
        resolved-by: tx-sender,
        resolved-at: burn-block-height,
        final-vote-count: (get vote-count option-data)
      }
    )
    (map-set debates
      { debate-id: debate-id }
      (merge debate-data { status: status-resolved })
    )
    (var-set total-resolved-debates (+ (var-get total-resolved-debates) u1))
    (ok true)
  )
)

(define-public (add-highlighted-argument (debate-id uint) (argument-id uint) (argument-text (string-utf8 512)) (supporting-option uint) (highlight-level uint))
  (let
    (
      (debate-data (unwrap! (map-get? debates { debate-id: debate-id }) err-not-found))
    )
    (asserts! (is-debate-open debate-id) err-debate-closed)
    (map-set highlighted-arguments
      { debate-id: debate-id, argument-id: argument-id }
      {
        author: tx-sender,
        argument-text: argument-text,
        supporting-option: supporting-option,
        highlight-level: highlight-level,
        upvotes: u0
      }
    )
    (ok true)
  )
)

(define-public (upvote-argument (debate-id uint) (argument-id uint))
  (let
    (
      (argument-data (unwrap! (map-get? highlighted-arguments { debate-id: debate-id, argument-id: argument-id }) err-not-found))
    )
    (map-set highlighted-arguments
      { debate-id: debate-id, argument-id: argument-id }
      (merge argument-data { upvotes: (+ (get upvotes argument-data) u1) })
    )
    (ok true)
  )
)

;; title: bikeshed-highlighter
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

