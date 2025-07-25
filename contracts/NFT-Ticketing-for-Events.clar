

(define-non-fungible-token event-ticket uint)

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u101))
(define-constant ERR-TICKET-NOT-FOUND (err u102))
(define-constant ERR-EVENT-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-OWNED (err u104))
(define-constant ERR-INVALID-PRICE (err u105))
(define-constant ERR-RESALE-NOT-ALLOWED (err u106))
(define-constant ERR-PRICE-CEILING-EXCEEDED (err u107))
(define-constant ERR-EVENT-ENDED (err u108))
(define-constant ERR-ALREADY-USED (err u109))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u110))

(define-data-var next-ticket-id uint u1)
(define-data-var next-event-id uint u1)

(define-map events
  uint
  {
    name: (string-ascii 64),
    venue: (string-ascii 64),
    date: uint,
    organizer: principal,
    max-tickets: uint,
    base-price: uint,
    price-ceiling: uint,
    resale-allowed: bool,
    max-resales: uint,
    active: bool
  }
)

(define-map tickets
  uint
  {
    event-id: uint,
    seat-number: (string-ascii 16),
    tier: (string-ascii 16),
    original-price: uint,
    current-price: uint,
    resale-count: uint,
    used: bool,
    owner: principal
  }
)

(define-map event-ticket-count uint uint)
(define-map user-event-tickets {user: principal, event-id: uint} uint)

(define-public (create-event 
  (name (string-ascii 64))
  (venue (string-ascii 64))
  (date uint)
  (max-tickets uint)
  (base-price uint)
  (price-ceiling uint)
  (resale-allowed bool)
  (max-resales uint)
)
  (let ((event-id (var-get next-event-id)))
    (asserts! (> max-tickets u0) ERR-INVALID-PRICE)
    (asserts! (> base-price u0) ERR-INVALID-PRICE)
    (asserts! (>= price-ceiling base-price) ERR-INVALID-PRICE)
    (asserts! (> date stacks-block-height) ERR-EVENT-ENDED)
    (map-set events event-id
      {
        name: name,
        venue: venue,
        date: date,
        organizer: tx-sender,
        max-tickets: max-tickets,
        base-price: base-price,
        price-ceiling: price-ceiling,
        resale-allowed: resale-allowed,
        max-resales: max-resales,
        active: true
      }
    )
    (map-set event-ticket-count event-id u0)
    (var-set next-event-id (+ event-id u1))
    (ok event-id)
  )
)

(define-public (mint-ticket
  (event-id uint)
  (seat-number (string-ascii 16))
  (tier (string-ascii 16))
  (recipient principal)
)
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (ticket-id (var-get next-ticket-id))
    (current-count (default-to u0 (map-get? event-ticket-count event-id)))
  )
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (< current-count (get max-tickets event)) ERR-INVALID-PRICE)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    
    (try! (nft-mint? event-ticket ticket-id recipient))
    
    (map-set tickets ticket-id
      {
        event-id: event-id,
        seat-number: seat-number,
        tier: tier,
        original-price: (get base-price event),
        current-price: (get base-price event),
        resale-count: u0,
        used: false,
        owner: recipient
      }
    )
    
    (map-set event-ticket-count event-id (+ current-count u1))
    (var-set next-ticket-id (+ ticket-id u1))
    (ok ticket-id)
  )
)

(define-public (purchase-ticket
  (event-id uint)
  (seat-number (string-ascii 16))
  (tier (string-ascii 16))
)
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (ticket-price (get base-price event))
  )
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    
    (try! (stx-transfer? ticket-price tx-sender (get organizer event)))
    (mint-ticket event-id seat-number tier tx-sender)
  )
)

(define-public (resell-ticket
  (ticket-id uint)
  (new-price uint)
  (buyer principal)
)
  (let (
    (ticket (unwrap! (map-get? tickets ticket-id) ERR-TICKET-NOT-FOUND))
    (event (unwrap! (map-get? events (get event-id ticket)) ERR-EVENT-NOT-FOUND))
    (owner (unwrap! (nft-get-owner? event-ticket ticket-id) ERR-TICKET-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender owner) ERR-NOT-AUTHORIZED)
    (asserts! (get resale-allowed event) ERR-RESALE-NOT-ALLOWED)
    (asserts! (< (get resale-count ticket) (get max-resales event)) ERR-RESALE-NOT-ALLOWED)
    (asserts! (<= new-price (get price-ceiling event)) ERR-PRICE-CEILING-EXCEEDED)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    (asserts! (not (get used ticket)) ERR-ALREADY-USED)
    
    (try! (stx-transfer? new-price buyer owner))
    (try! (nft-transfer? event-ticket ticket-id owner buyer))
    
    (map-set tickets ticket-id
      (merge ticket
        {
          current-price: new-price,
          resale-count: (+ (get resale-count ticket) u1),
          owner: buyer
        }
      )
    )
    (ok true)
  )
)

(define-public (use-ticket (ticket-id uint))
  (let (
    (ticket (unwrap! (map-get? tickets ticket-id) ERR-TICKET-NOT-FOUND))
    (event (unwrap! (map-get? events (get event-id ticket)) ERR-EVENT-NOT-FOUND))
    (owner (unwrap! (nft-get-owner? event-ticket ticket-id) ERR-TICKET-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender owner) (is-eq tx-sender (get organizer event))) ERR-NOT-AUTHORIZED)
    (asserts! (not (get used ticket)) ERR-ALREADY-USED)
    
    (map-set tickets ticket-id
      (merge ticket { used: true })
    )
    (ok true)
  )
)

(define-public (deactivate-event (event-id uint))
  (let ((event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (map-set events event-id
      (merge event { active: false })
    )
    (ok true)
  )
)

(define-public (update-event-price-ceiling
  (event-id uint)
  (new-ceiling uint)
)
  (let ((event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (asserts! (>= new-ceiling (get base-price event)) ERR-INVALID-PRICE)
    (map-set events event-id
      (merge event { price-ceiling: new-ceiling })
    )
    (ok true)
  )
)

(define-read-only (get-last-token-id)
  (ok (- (var-get next-ticket-id) u1))
)

(define-read-only (get-token-uri (token-id uint))
  (ok none)
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? event-ticket token-id))
)

(define-read-only (get-event (event-id uint))
  (map-get? events event-id)
)

(define-read-only (get-ticket (ticket-id uint))
  (map-get? tickets ticket-id)
)

(define-read-only (get-event-ticket-count (event-id uint))
  (default-to u0 (map-get? event-ticket-count event-id))
)

(define-read-only (get-user-event-tickets (user principal) (event-id uint))
  (default-to u0 (map-get? user-event-tickets {user: user, event-id: event-id}))
)

(define-read-only (is-ticket-valid (ticket-id uint))
  (match (map-get? tickets ticket-id)
    ticket (and 
      (not (get used ticket))
      (match (map-get? events (get event-id ticket))
        event (and
          (get active event)
          (> (get date event) stacks-block-height)
        )
        false
      )
    )
    false
  )
)

(define-read-only (can-resell-ticket (ticket-id uint))
  (match (map-get? tickets ticket-id)
    ticket (match (map-get? events (get event-id ticket))
      event (and
        (get resale-allowed event)
        (< (get resale-count ticket) (get max-resales event))
        (not (get used ticket))
        (> (get date event) stacks-block-height)
      )
      false
    )
    false
  )
)

(define-read-only (get-max-resale-price (ticket-id uint))
  (match (map-get? tickets ticket-id)
    ticket (match (map-get? events (get event-id ticket))
      event (some (get price-ceiling event))
      none
    )
    none
  )
)
