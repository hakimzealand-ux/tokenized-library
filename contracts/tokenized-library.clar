;; title: tokenized-library
;; version: 1.0.0
;; summary: NFT-based e-library membership system with tiered book access
;; description: Smart contract managing digital library memberships as NFTs with tiered access control

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-tier (err u103))
(define-constant err-expired-membership (err u104))
(define-constant err-insufficient-tier (err u105))
(define-constant err-invalid-duration (err u106))
(define-constant err-book-unavailable (err u107))
(define-constant err-invalid-membership (err u108))
(define-constant err-not-member (err u109))
(define-constant err-transfer-failed (err u110))

;; Membership tier constants
(define-constant tier-bronze u1)
(define-constant tier-silver u2)
(define-constant tier-gold u3)
(define-constant tier-platinum u4)

;; Duration constants (in blocks, ~10 min per block)
(define-constant duration-30-days u4320)   ;; 30 days
(define-constant duration-90-days u12960)  ;; 90 days
(define-constant duration-180-days u25920) ;; 180 days
(define-constant duration-365-days u52560) ;; 365 days

;; Pricing constants (in micro-STX)
(define-constant price-bronze-30 u1000000)    ;; 1 STX
(define-constant price-bronze-90 u2500000)    ;; 2.5 STX
(define-constant price-silver-30 u2000000)    ;; 2 STX
(define-constant price-silver-90 u5000000)    ;; 5 STX
(define-constant price-gold-30 u4000000)      ;; 4 STX
(define-constant price-gold-90 u10000000)     ;; 10 STX
(define-constant price-platinum-30 u8000000)  ;; 8 STX
(define-constant price-platinum-90 u20000000) ;; 20 STX

;; Data Variables
(define-data-var membership-id-nonce uint u0)
(define-data-var book-id-nonce uint u0)
(define-data-var total-revenue uint u0)
(define-data-var total-members uint u0)
(define-data-var total-active-members uint u0)

;; Data Maps

;; Membership NFT data
(define-map memberships
  uint
  {
    owner: principal,
    tier: uint,
    start-block: uint,
    expiry-block: uint,
    active: bool,
    books-accessed: uint
  }
)

;; User membership tracking
(define-map user-memberships
  principal
  uint
)

;; Book catalog
(define-map books
  uint
  {
    title: (string-ascii 100),
    author: (string-ascii 50),
    isbn: (string-ascii 20),
    category: (string-ascii 30),
    required-tier: uint,
    available: bool,
    total-accesses: uint,
    added-at: uint
  }
)

;; Book access logs
(define-map access-logs
  { membership-id: uint, book-id: uint }
  {
    access-count: uint,
    last-accessed: uint,
    first-accessed: uint
  }
)

;; User reading history
(define-map reading-history
  { user: principal, book-id: uint }
  bool
)

;; Membership tier statistics
(define-map tier-stats
  uint
  {
    total-members: uint,
    active-members: uint,
    revenue-generated: uint
  }
)

;; Private Functions

;; Calculate membership price based on tier and duration
(define-private (calculate-price (tier uint) (duration uint))
  (if (is-eq tier tier-bronze)
    (if (is-eq duration duration-30-days)
      price-bronze-30
      (if (is-eq duration duration-90-days)
        price-bronze-90
        (if (is-eq duration duration-180-days)
          (* price-bronze-90 u2)
          (* price-bronze-90 u4))))
    (if (is-eq tier tier-silver)
      (if (is-eq duration duration-30-days)
        price-silver-30
        (if (is-eq duration duration-90-days)
          price-silver-90
          (if (is-eq duration duration-180-days)
            (* price-silver-90 u2)
            (* price-silver-90 u4))))
      (if (is-eq tier tier-gold)
        (if (is-eq duration duration-30-days)
          price-gold-30
          (if (is-eq duration duration-90-days)
            price-gold-90
            (if (is-eq duration duration-180-days)
              (* price-gold-90 u2)
              (* price-gold-90 u4))))
        (if (is-eq tier tier-platinum)
          (if (is-eq duration duration-30-days)
            price-platinum-30
            (if (is-eq duration duration-90-days)
              price-platinum-90
              (if (is-eq duration duration-180-days)
                (* price-platinum-90 u2)
                (* price-platinum-90 u4))))
          u0))))
)

;; Validate tier level
(define-private (is-valid-tier (tier uint))
  (and (>= tier tier-bronze) (<= tier tier-platinum))
)

;; Validate duration
(define-private (is-valid-duration (duration uint))
  (or
    (is-eq duration duration-30-days)
    (or
      (is-eq duration duration-90-days)
      (or
        (is-eq duration duration-180-days)
        (is-eq duration duration-365-days))))
)

;; Check if membership is active
(define-private (is-membership-active (membership-id uint))
  (match (map-get? memberships membership-id)
    membership
      (and
        (get active membership)
        (< stacks-block-height (get expiry-block membership)))
    false)
)

;; Update tier statistics
(define-private (update-tier-stats (tier uint) (revenue uint) (is-new bool))
  (let
    (
      (current-stats (default-to
        { total-members: u0, active-members: u0, revenue-generated: u0 }
        (map-get? tier-stats tier)))
    )
    (map-set tier-stats tier
      {
        total-members: (if is-new
          (+ (get total-members current-stats) u1)
          (get total-members current-stats)),
        active-members: (+ (get active-members current-stats) u1),
        revenue-generated: (+ (get revenue-generated current-stats) revenue)
      })
    (ok true))
)

;; Public Functions

;; Mint new membership NFT
(define-public (mint-membership (tier uint) (duration uint))
  (let
    (
      (membership-id (+ (var-get membership-id-nonce) u1))
      (price (calculate-price tier duration))
      (expiry (+ stacks-block-height duration))
      (has-existing (is-some (map-get? user-memberships tx-sender)))
    )
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (is-valid-duration duration) err-invalid-duration)
    (asserts! (> price u0) err-invalid-tier)
    
    ;; Transfer payment to contract
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    ;; Create membership
    (map-set memberships membership-id
      {
        owner: tx-sender,
        tier: tier,
        start-block: stacks-block-height,
        expiry-block: expiry,
        active: true,
        books-accessed: u0
      })
    
    ;; Update user membership tracking
    (map-set user-memberships tx-sender membership-id)
    
    ;; Update statistics
    (var-set membership-id-nonce membership-id)
    (var-set total-revenue (+ (var-get total-revenue) price))
    (if (not has-existing)
      (var-set total-members (+ (var-get total-members) u1))
      true)
    (var-set total-active-members (+ (var-get total-active-members) u1))
    
    ;; Update tier stats
    (unwrap! (update-tier-stats tier price (not has-existing)) err-invalid-tier)
    
    (ok membership-id))
)

;; Renew existing membership
(define-public (renew-membership (membership-id uint) (duration uint))
  (let
    (
      (membership (unwrap! (map-get? memberships membership-id) err-not-found))
      (price (calculate-price (get tier membership) duration))
      (new-expiry (+ stacks-block-height duration))
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-owner-only)
    (asserts! (is-valid-duration duration) err-invalid-duration)
    
    ;; Transfer payment
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    ;; Update membership
    (map-set memberships membership-id
      (merge membership { expiry-block: new-expiry, active: true }))
    
    ;; Update statistics
    (var-set total-revenue (+ (var-get total-revenue) price))
    (unwrap! (update-tier-stats (get tier membership) price false) err-invalid-tier)
    
    (ok true))
)

;; Upgrade membership tier
(define-public (upgrade-membership (membership-id uint) (new-tier uint))
  (let
    (
      (membership (unwrap! (map-get? memberships membership-id) err-not-found))
      (current-tier (get tier membership))
      (upgrade-fee (* (- new-tier current-tier) u500000)) ;; 0.5 STX per tier upgrade
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-owner-only)
    (asserts! (is-valid-tier new-tier) err-invalid-tier)
    (asserts! (> new-tier current-tier) err-invalid-tier)
    (asserts! (is-membership-active membership-id) err-expired-membership)
    
    ;; Transfer upgrade fee
    (try! (stx-transfer? upgrade-fee tx-sender (as-contract tx-sender)))
    
    ;; Update membership
    (map-set memberships membership-id
      (merge membership { tier: new-tier }))
    
    ;; Update statistics
    (var-set total-revenue (+ (var-get total-revenue) upgrade-fee))
    
    (ok true))
)

;; Transfer membership to another user
(define-public (transfer-membership (membership-id uint) (new-owner principal))
  (let
    (
      (membership (unwrap! (map-get? memberships membership-id) err-not-found))
    )
    (asserts! (is-eq (get owner membership) tx-sender) err-owner-only)
    (asserts! (is-membership-active membership-id) err-expired-membership)
    
    ;; Update membership owner
    (map-set memberships membership-id
      (merge membership { owner: new-owner }))
    
    ;; Update user mappings
    (map-delete user-memberships tx-sender)
    (map-set user-memberships new-owner membership-id)
    
    (ok true))
)

;; Add book to catalog (owner only)
(define-public (add-book
  (title (string-ascii 100))
  (author (string-ascii 50))
  (isbn (string-ascii 20))
  (category (string-ascii 30))
  (required-tier uint))
  (let
    (
      (book-id (+ (var-get book-id-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-tier required-tier) err-invalid-tier)
    
    (map-set books book-id
      {
        title: title,
        author: author,
        isbn: isbn,
        category: category,
        required-tier: required-tier,
        available: true,
        total-accesses: u0,
        added-at: stacks-block-height
      })
    
    (var-set book-id-nonce book-id)
    (ok book-id))
)

;; Update book availability (owner only)
(define-public (update-book-availability (book-id uint) (available bool))
  (let
    (
      (book (unwrap! (map-get? books book-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set books book-id
      (merge book { available: available }))
    
    (ok true))
)

;; Access a book (requires valid membership)
(define-public (access-book (book-id uint))
  (let
    (
      (membership-id (unwrap! (map-get? user-memberships tx-sender) err-not-member))
      (membership (unwrap! (map-get? memberships membership-id) err-invalid-membership))
      (book (unwrap! (map-get? books book-id) err-not-found))
      (current-log (default-to
        { access-count: u0, last-accessed: u0, first-accessed: u0 }
        (map-get? access-logs { membership-id: membership-id, book-id: book-id })))
    )
    ;; Validate membership and access
    (asserts! (is-membership-active membership-id) err-expired-membership)
    (asserts! (get available book) err-book-unavailable)
    (asserts! (>= (get tier membership) (get required-tier book)) err-insufficient-tier)
    
    ;; Update access logs
    (map-set access-logs
      { membership-id: membership-id, book-id: book-id }
      {
        access-count: (+ (get access-count current-log) u1),
        last-accessed: stacks-block-height,
        first-accessed: (if (is-eq (get access-count current-log) u0)
          stacks-block-height
          (get first-accessed current-log))
      })
    
    ;; Update book statistics
    (map-set books book-id
      (merge book { total-accesses: (+ (get total-accesses book) u1) }))
    
    ;; Update membership statistics
    (map-set memberships membership-id
      (merge membership { books-accessed: (+ (get books-accessed membership) u1) }))
    
    ;; Update reading history
    (map-set reading-history
      { user: tx-sender, book-id: book-id }
      true)
    
    (ok true))
)

;; Read-Only Functions

;; Get membership details
(define-read-only (get-membership (membership-id uint))
  (ok (map-get? memberships membership-id))
)

;; Get user's membership ID
(define-read-only (get-user-membership (user principal))
  (ok (map-get? user-memberships user))
)

;; Check if membership is active
(define-read-only (check-membership-status (membership-id uint))
  (ok (is-membership-active membership-id))
)

;; Get book details
(define-read-only (get-book (book-id uint))
  (ok (map-get? books book-id))
)

;; Check if user can access a book
(define-read-only (check-book-access (membership-id uint) (book-id uint))
  (match (map-get? memberships membership-id)
    membership
      (match (map-get? books book-id)
        book
          (ok (and
            (is-membership-active membership-id)
            (get available book)
            (>= (get tier membership) (get required-tier book))))
        (ok false))
    (ok false))
)

;; Get access log for membership and book
(define-read-only (get-access-log (membership-id uint) (book-id uint))
  (ok (map-get? access-logs { membership-id: membership-id, book-id: book-id }))
)

;; Check if user has read a book
(define-read-only (has-user-read-book (user principal) (book-id uint))
  (ok (default-to false (map-get? reading-history { user: user, book-id: book-id })))
)

;; Get total revenue
(define-read-only (get-total-revenue)
  (ok (var-get total-revenue))
)

;; Get total members count
(define-read-only (get-total-members)
  (ok (var-get total-members))
)

;; Get active members count
(define-read-only (get-active-members)
  (ok (var-get total-active-members))
)

;; Get tier statistics
(define-read-only (get-tier-statistics (tier uint))
  (ok (map-get? tier-stats tier))
)

;; Get total books in catalog
(define-read-only (get-total-books)
  (ok (var-get book-id-nonce))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

