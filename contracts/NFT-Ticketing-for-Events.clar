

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
(define-constant ERR-AUCTION-NOT-FOUND (err u111))
(define-constant ERR-AUCTION-ENDED (err u112))
(define-constant ERR-BID-TOO-LOW (err u113))
(define-constant ERR-AUCTION-NOT-ENDED (err u114))
(define-constant ERR-AUCTION-EXISTS (err u115))
(define-constant ERR-BUNDLE-NOT-FOUND (err u116))
(define-constant ERR-BUNDLE-INACTIVE (err u117))
(define-constant ERR-BUNDLE-SOLD-OUT (err u118))
(define-constant ERR-INVALID-BUNDLE-SIZE (err u119))
(define-constant ERR-ANALYTICS-NOT-FOUND (err u120))
(define-constant ERR-INVALID-TIME-PERIOD (err u121))
(define-constant ERR-WAITLIST-FULL (err u122))
(define-constant ERR-NOT-ON-WAITLIST (err u123))
(define-constant ERR-WAITLIST-EXPIRED (err u124))
(define-constant ERR-NO-PRIORITY-ACCESS (err u125))

(define-data-var next-ticket-id uint u1)
(define-data-var next-event-id uint u1)
(define-data-var next-auction-id uint u1)
(define-data-var next-bundle-id uint u1)
(define-data-var next-analytics-id uint u1)
(define-data-var next-waitlist-id uint u1)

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

(define-map auctions
  uint
  {
    ticket-id: uint,
    seller: principal,
    starting-price: uint,
    current-price: uint,
    highest-bidder: (optional principal),
    end-block: uint,
    active: bool,
    finalized: bool
  }
)

(define-map ticket-auctions uint uint)

(define-map bundles
  uint
  {
    event-id: uint,
    name: (string-ascii 64),
    ticket-count: uint,
    discount-percent: uint,
    max-purchases: uint,
    current-purchases: uint,
    active: bool,
    creator: principal
  }
)

(define-map bundle-purchases
  {bundle-id: uint, buyer: principal}
  uint
)

;; Event Analytics Maps
(define-map event-analytics
  uint
  {
    total-revenue: uint,
    tickets-sold: uint,
    peak-sales-block: uint,
    peak-daily-sales: uint,
    average-price: uint,
    first-sale-block: uint,
    sellout-block: (optional uint),
    total-resales: uint,
    resale-revenue: uint,
    bundle-sales: uint,
    bundle-revenue: uint
  }
)

(define-map daily-sales-metrics
  {event-id: uint, day-block: uint}
  {
    sales-count: uint,
    revenue: uint,
    resale-count: uint,
    resale-revenue: uint,
    bundle-sales: uint,
    bundle-revenue: uint
  }
)

(define-map tier-analytics
  {event-id: uint, tier: (string-ascii 16)}
  {
    tickets-sold: uint,
    total-revenue: uint,
    average-price: uint,
    resale-count: uint,
    resale-revenue: uint
  }
)

(define-map waitlists
  uint
  {
    event-id: uint,
    max-size: uint,
    current-size: uint,
    priority-window-blocks: uint,
    active: bool,
    created-block: uint
  }
)

(define-map waitlist-entries
  {waitlist-id: uint, user: principal}
  {
    position: uint,
    joined-block: uint,
    notified: bool,
    priority-expires: uint
  }
)

(define-map event-waitlists uint uint)

(define-map priority-access
  {event-id: uint, user: principal}
  {
    granted-block: uint,
    expires-block: uint,
    used: bool
  }
)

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
    (init-event-analytics event-id)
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
    (let ((ticket-id-result (try! (mint-ticket event-id seat-number tier tx-sender))))
      (record-ticket-sale-analytics event-id ticket-price tier false)
      (ok ticket-id-result)
    )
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
    (record-ticket-sale-analytics (get event-id ticket) new-price (get tier ticket) true)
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

;; Analytics Helper Functions
(define-private (init-event-analytics (event-id uint))
  (begin
    (map-set event-analytics event-id
      {
        total-revenue: u0,
        tickets-sold: u0,
        peak-sales-block: u0,
        peak-daily-sales: u0,
        average-price: u0,
        first-sale-block: u0,
        sellout-block: none,
        total-resales: u0,
        resale-revenue: u0,
        bundle-sales: u0,
        bundle-revenue: u0
      }
    )
    true
  )
)

(define-private (get-day-block (height uint))
  ;; Convert block height to day (assuming 144 blocks per day)
  (/ height u144)
)

(define-private (record-ticket-sale-analytics
  (event-id uint)
  (price uint)
  (tier (string-ascii 16))
  (is-resale bool)
)
  (let (
    (current-analytics (default-to 
      {
        total-revenue: u0,
        tickets-sold: u0,
        peak-sales-block: u0,
        peak-daily-sales: u0,
        average-price: u0,
        first-sale-block: u0,
        sellout-block: none,
        total-resales: u0,
        resale-revenue: u0,
        bundle-sales: u0,
        bundle-revenue: u0
      }
      (map-get? event-analytics event-id)
    ))
    (day-block (get-day-block stacks-block-height))
    (current-daily (default-to
      {
        sales-count: u0,
        revenue: u0,
        resale-count: u0,
        resale-revenue: u0,
        bundle-sales: u0,
        bundle-revenue: u0
      }
      (map-get? daily-sales-metrics {event-id: event-id, day-block: day-block})
    ))
    (current-tier (default-to
      {
        tickets-sold: u0,
        total-revenue: u0,
        average-price: u0,
        resale-count: u0,
        resale-revenue: u0
      }
      (map-get? tier-analytics {event-id: event-id, tier: tier})
    ))
    (new-total-tickets (if is-resale (get tickets-sold current-analytics) (+ (get tickets-sold current-analytics) u1)))
    (new-total-revenue (+ (get total-revenue current-analytics) price))
    (new-average-price (if (> new-total-tickets u0) (/ new-total-revenue new-total-tickets) u0))
    (first-sale (if (and (not is-resale) (is-eq (get first-sale-block current-analytics) u0)) stacks-block-height (get first-sale-block current-analytics)))
  )
    ;; Update event analytics
    (map-set event-analytics event-id
      (merge current-analytics
        {
          total-revenue: new-total-revenue,
          tickets-sold: new-total-tickets,
          average-price: new-average-price,
          first-sale-block: first-sale,
          total-resales: (if is-resale (+ (get total-resales current-analytics) u1) (get total-resales current-analytics)),
          resale-revenue: (if is-resale (+ (get resale-revenue current-analytics) price) (get resale-revenue current-analytics))
        }
      )
    )
    
    ;; Update daily metrics
    (map-set daily-sales-metrics {event-id: event-id, day-block: day-block}
      (merge current-daily
        {
          sales-count: (if is-resale (get sales-count current-daily) (+ (get sales-count current-daily) u1)),
          revenue: (+ (get revenue current-daily) price),
          resale-count: (if is-resale (+ (get resale-count current-daily) u1) (get resale-count current-daily)),
          resale-revenue: (if is-resale (+ (get resale-revenue current-daily) price) (get resale-revenue current-daily))
        }
      )
    )
    
    ;; Update tier analytics
    (map-set tier-analytics {event-id: event-id, tier: tier}
      (merge current-tier
        {
          tickets-sold: (if is-resale (get tickets-sold current-tier) (+ (get tickets-sold current-tier) u1)),
          total-revenue: (+ (get total-revenue current-tier) price),
          average-price: (let ((tier-tickets (if is-resale (get tickets-sold current-tier) (+ (get tickets-sold current-tier) u1))))
                          (if (> tier-tickets u0) (/ (+ (get total-revenue current-tier) price) tier-tickets) u0)),
          resale-count: (if is-resale (+ (get resale-count current-tier) u1) (get resale-count current-tier)),
          resale-revenue: (if is-resale (+ (get resale-revenue current-tier) price) (get resale-revenue current-tier))
        }
      )
    )
    true
  )
)

(define-private (record-bundle-sale-analytics
  (event-id uint)
  (bundle-price uint)
  (ticket-count uint)
)
  (let (
    (current-analytics (default-to 
      {
        total-revenue: u0,
        tickets-sold: u0,
        peak-sales-block: u0,
        peak-daily-sales: u0,
        average-price: u0,
        first-sale-block: u0,
        sellout-block: none,
        total-resales: u0,
        resale-revenue: u0,
        bundle-sales: u0,
        bundle-revenue: u0
      }
      (map-get? event-analytics event-id)
    ))
    (day-block (get-day-block stacks-block-height))
    (current-daily (default-to
      {
        sales-count: u0,
        revenue: u0,
        resale-count: u0,
        resale-revenue: u0,
        bundle-sales: u0,
        bundle-revenue: u0
      }
      (map-get? daily-sales-metrics {event-id: event-id, day-block: day-block})
    ))
  )
    ;; Update event analytics for bundle
    (map-set event-analytics event-id
      (merge current-analytics
        {
          total-revenue: (+ (get total-revenue current-analytics) bundle-price),
          tickets-sold: (+ (get tickets-sold current-analytics) ticket-count),
          bundle-sales: (+ (get bundle-sales current-analytics) u1),
          bundle-revenue: (+ (get bundle-revenue current-analytics) bundle-price),
          average-price: (let ((new-total-tickets (+ (get tickets-sold current-analytics) ticket-count))
                              (new-total-revenue (+ (get total-revenue current-analytics) bundle-price)))
                         (if (> new-total-tickets u0) (/ new-total-revenue new-total-tickets) u0))
        }
      )
    )
    
    ;; Update daily metrics for bundle
    (map-set daily-sales-metrics {event-id: event-id, day-block: day-block}
      (merge current-daily
        {
          revenue: (+ (get revenue current-daily) bundle-price),
          bundle-sales: (+ (get bundle-sales current-daily) u1),
          bundle-revenue: (+ (get bundle-revenue current-daily) bundle-price)
        }
      )
    )
    true
  )
)

(define-public (generate-event-report (event-id uint))
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (analytics (unwrap! (map-get? event-analytics event-id) ERR-ANALYTICS-NOT-FOUND))
    (tickets-sold (get tickets-sold analytics))
    (max-tickets (get max-tickets event))
    (sellout-percentage (if (> max-tickets u0) (* (/ tickets-sold max-tickets) u100) u0))
  )
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (ok {
      event-id: event-id,
      tickets-sold: tickets-sold,
      max-tickets: max-tickets,
      sellout-percentage: sellout-percentage,
      total-revenue: (get total-revenue analytics),
      average-price: (get average-price analytics),
      total-resales: (get total-resales analytics),
      resale-revenue: (get resale-revenue analytics),
      bundle-sales: (get bundle-sales analytics),
      bundle-revenue: (get bundle-revenue analytics),
      roi: (if (> (get base-price event) u0) 
            (/ (* (get total-revenue analytics) u100) (* (get base-price event) max-tickets))
            u0)
    })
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

(define-public (create-auction
  (ticket-id uint)
  (starting-price uint)
  (duration-blocks uint)
)
  (let (
    (ticket (unwrap! (map-get? tickets ticket-id) ERR-TICKET-NOT-FOUND))
    (event (unwrap! (map-get? events (get event-id ticket)) ERR-EVENT-NOT-FOUND))
    (owner (unwrap! (nft-get-owner? event-ticket ticket-id) ERR-TICKET-NOT-FOUND))
    (auction-id (var-get next-auction-id))
  )
    (asserts! (is-eq tx-sender owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (get used ticket)) ERR-ALREADY-USED)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    (asserts! (is-none (map-get? ticket-auctions ticket-id)) ERR-AUCTION-EXISTS)
    (asserts! (> starting-price u0) ERR-INVALID-PRICE)
    (asserts! (> duration-blocks u0) ERR-INVALID-PRICE)
    
    (map-set auctions auction-id
      {
        ticket-id: ticket-id,
        seller: owner,
        starting-price: starting-price,
        current-price: starting-price,
        highest-bidder: none,
        end-block: (+ stacks-block-height duration-blocks),
        active: true,
        finalized: false
      }
    )
    
    (map-set ticket-auctions ticket-id auction-id)
    (var-set next-auction-id (+ auction-id u1))
    (ok auction-id)
  )
)

(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) ERR-AUCTION-NOT-FOUND))
    (ticket (unwrap! (map-get? tickets (get ticket-id auction)) ERR-TICKET-NOT-FOUND))
    (event (unwrap! (map-get? events (get event-id ticket)) ERR-EVENT-NOT-FOUND))
  )
    (asserts! (get active auction) ERR-AUCTION-NOT-FOUND)
    (asserts! (> (get end-block auction) stacks-block-height) ERR-AUCTION-ENDED)
    (asserts! (> bid-amount (get current-price auction)) ERR-BID-TOO-LOW)
    (asserts! (<= bid-amount (get price-ceiling event)) ERR-PRICE-CEILING-EXCEEDED)
    (asserts! (not (is-eq tx-sender (get seller auction))) ERR-NOT-AUTHORIZED)
    
    (match (get highest-bidder auction)
      previous-bidder (try! (stx-transfer? (get current-price auction) (as-contract tx-sender) previous-bidder))
      true
    )
    
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
    
    (map-set auctions auction-id
      (merge auction
        {
          current-price: bid-amount,
          highest-bidder: (some tx-sender)
        }
      )
    )
    (ok true)
  )
)

(define-public (finalize-auction (auction-id uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) ERR-AUCTION-NOT-FOUND))
    (ticket-id (get ticket-id auction))
    (ticket (unwrap! (map-get? tickets ticket-id) ERR-TICKET-NOT-FOUND))
    (seller (get seller auction))
  )
    (asserts! (get active auction) ERR-AUCTION-NOT-FOUND)
    (asserts! (<= (get end-block auction) stacks-block-height) ERR-AUCTION-NOT-ENDED)
    (asserts! (not (get finalized auction)) ERR-AUCTION-NOT-FOUND)
    
    (match (get highest-bidder auction)
      winner (begin
        (try! (as-contract (stx-transfer? (get current-price auction) tx-sender seller)))
        (try! (nft-transfer? event-ticket ticket-id seller winner))
        (map-set tickets ticket-id
          (merge ticket
            {
              current-price: (get current-price auction),
              resale-count: (+ (get resale-count ticket) u1),
              owner: winner
            }
          )
        )
      )
      true
    )
    
    (map-set auctions auction-id
      (merge auction
        {
          active: false,
          finalized: true
        }
      )
    )
    
    (map-delete ticket-auctions ticket-id)
    (ok true)
  )
)

(define-public (cancel-auction (auction-id uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) ERR-AUCTION-NOT-FOUND))
    (seller (get seller auction))
    (ticket-id (get ticket-id auction))
  )
    (asserts! (is-eq tx-sender seller) ERR-NOT-AUTHORIZED)
    (asserts! (get active auction) ERR-AUCTION-NOT-FOUND)
    (asserts! (is-none (get highest-bidder auction)) ERR-BID-TOO-LOW)
    
    (map-set auctions auction-id
      (merge auction
        {
          active: false,
          finalized: true
        }
      )
    )
    
    (map-delete ticket-auctions ticket-id)
    (ok true)
  )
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

(define-read-only (get-auction (auction-id uint))
  (map-get? auctions auction-id)
)

(define-read-only (get-ticket-auction (ticket-id uint))
  (match (map-get? ticket-auctions ticket-id)
    auction-id (map-get? auctions auction-id)
    none
  )
)

(define-read-only (is-auction-active (auction-id uint))
  (match (map-get? auctions auction-id)
    auction (and
      (get active auction)
      (> (get end-block auction) stacks-block-height)
    )
    false
  )
)

(define-public (create-bundle
  (event-id uint)
  (name (string-ascii 64))
  (ticket-count uint)
  (discount-percent uint)
  (max-purchases uint)
)
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (bundle-id (var-get next-bundle-id))
  )
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    (asserts! (and (>= ticket-count u2) (<= ticket-count u10)) ERR-INVALID-BUNDLE-SIZE)
    (asserts! (and (> discount-percent u0) (<= discount-percent u50)) ERR-INVALID-PRICE)
    (asserts! (> max-purchases u0) ERR-INVALID-PRICE)
    
    (map-set bundles bundle-id
      {
        event-id: event-id,
        name: name,
        ticket-count: ticket-count,
        discount-percent: discount-percent,
        max-purchases: max-purchases,
        current-purchases: u0,
        active: true,
        creator: tx-sender
      }
    )
    
    (var-set next-bundle-id (+ bundle-id u1))
    (ok bundle-id)
  )
)

(define-public (purchase-bundle
  (bundle-id uint)
  (seat-number (string-ascii 16))
  (tier (string-ascii 16))
)
  (let (
    (bundle (unwrap! (map-get? bundles bundle-id) ERR-BUNDLE-NOT-FOUND))
    (event (unwrap! (map-get? events (get event-id bundle)) ERR-EVENT-NOT-FOUND))
    (base-price (get base-price event))
    (total-base-price (* base-price (get ticket-count bundle)))
    (discount-amount (/ (* total-base-price (get discount-percent bundle)) u100))
    (final-price (- total-base-price discount-amount))
    (current-count (default-to u0 (map-get? event-ticket-count (get event-id bundle))))
    (user-purchases (default-to u0 (map-get? bundle-purchases {bundle-id: bundle-id, buyer: tx-sender})))
  )
    (asserts! (get active bundle) ERR-BUNDLE-INACTIVE)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    (asserts! (< (get current-purchases bundle) (get max-purchases bundle)) ERR-BUNDLE-SOLD-OUT)
    (asserts! (is-eq user-purchases u0) ERR-ALREADY-OWNED)
    (asserts! (<= (+ current-count (get ticket-count bundle)) (get max-tickets event)) ERR-INVALID-PRICE)
    
    (try! (stx-transfer? final-price tx-sender (get organizer event)))
    
    (map-set bundles bundle-id
      (merge bundle
        {
          current-purchases: (+ (get current-purchases bundle) u1)
        }
      )
    )
    
    (map-set bundle-purchases
      {bundle-id: bundle-id, buyer: tx-sender}
      (get ticket-count bundle)
    )
    
    (record-bundle-sale-analytics (get event-id bundle) final-price (get ticket-count bundle))
    (ok bundle-id)
  )
)

(define-public (mint-bundle-ticket
  (bundle-id uint)
  (seat-number (string-ascii 16))
  (tier (string-ascii 16))
)
  (let (
    (bundle (unwrap! (map-get? bundles bundle-id) ERR-BUNDLE-NOT-FOUND))
    (event (unwrap! (map-get? events (get event-id bundle)) ERR-EVENT-NOT-FOUND))
    (user-purchased (default-to u0 (map-get? bundle-purchases {bundle-id: bundle-id, buyer: tx-sender})))
  )
    (asserts! (> user-purchased u0) ERR-NOT-AUTHORIZED)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    
    (mint-ticket (get event-id bundle) seat-number tier tx-sender)
  )
)

(define-public (deactivate-bundle (bundle-id uint))
  (let ((bundle (unwrap! (map-get? bundles bundle-id) ERR-BUNDLE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get creator bundle)) ERR-NOT-AUTHORIZED)
    (map-set bundles bundle-id
      (merge bundle { active: false })
    )
    (ok true)
  )
)

(define-read-only (get-bundle (bundle-id uint))
  (map-get? bundles bundle-id)
)

(define-read-only (get-bundle-price (bundle-id uint))
  (match (map-get? bundles bundle-id)
    bundle (match (map-get? events (get event-id bundle))
      event (let (
        (base-price (get base-price event))
        (total-base-price (* base-price (get ticket-count bundle)))
        (discount-amount (/ (* total-base-price (get discount-percent bundle)) u100))
      )
        (some (- total-base-price discount-amount))
      )
      none
    )
    none
  )
)

(define-read-only (get-user-bundle-purchases (bundle-id uint) (user principal))
  (default-to u0 (map-get? bundle-purchases {bundle-id: bundle-id, buyer: user}))
)

(define-read-only (is-bundle-available (bundle-id uint))
  (match (map-get? bundles bundle-id)
    bundle (and
      (get active bundle)
      (< (get current-purchases bundle) (get max-purchases bundle))
      (match (map-get? events (get event-id bundle))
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

;; Analytics Read-Only Functions
(define-read-only (get-event-analytics (event-id uint))
  (map-get? event-analytics event-id)
)

(define-read-only (get-daily-sales-metrics (event-id uint) (day-block uint))
  (map-get? daily-sales-metrics {event-id: event-id, day-block: day-block})
)

(define-read-only (get-tier-analytics (event-id uint) (tier (string-ascii 16)))
  (map-get? tier-analytics {event-id: event-id, tier: tier})
)

(define-read-only (calculate-event-roi (event-id uint))
  (match (map-get? events event-id)
    event (match (map-get? event-analytics event-id)
      analytics (let (
        (base-price (get base-price event))
        (max-tickets (get max-tickets event))
        (total-revenue (get total-revenue analytics))
        (potential-revenue (* base-price max-tickets))
      )
        (if (> potential-revenue u0)
          (some (/ (* total-revenue u100) potential-revenue))
          none
        )
      )
      none
    )
    none
  )
)

(define-read-only (get-sales-performance (event-id uint))
  (match (map-get? event-analytics event-id)
    analytics (match (map-get? events event-id)
      event (ok {
        tickets-sold: (get tickets-sold analytics),
        max-tickets: (get max-tickets event),
        sales-percentage: (let ((max-tickets (get max-tickets event)))
                          (if (> max-tickets u0)
                            (* (/ (get tickets-sold analytics) max-tickets) u100)
                            u0)),
        revenue-efficiency: (let ((base-price (get base-price event)) (max-tickets (get max-tickets event)))
                            (if (> (* base-price max-tickets) u0)
                              (* (/ (get total-revenue analytics) (* base-price max-tickets)) u100)
                              u0)),
        resale-activity: (get total-resales analytics),
        bundle-adoption: (get bundle-sales analytics)
      })
      ERR-EVENT-NOT-FOUND
    )
    ERR-ANALYTICS-NOT-FOUND
  )
)

(define-read-only (compare-tier-performance (event-id uint) (tier1 (string-ascii 16)) (tier2 (string-ascii 16)))
  (let (
    (tier1-data (map-get? tier-analytics {event-id: event-id, tier: tier1}))
    (tier2-data (map-get? tier-analytics {event-id: event-id, tier: tier2}))
  )
    (match tier1-data
      t1 (match tier2-data
        t2 (ok {
          tier1: tier1,
          tier1-sales: (get tickets-sold t1),
          tier1-avg-price: (get average-price t1),
          tier2: tier2,
          tier2-sales: (get tickets-sold t2),
          tier2-avg-price: (get average-price t2),
          better-performer: (if (> (get total-revenue t1) (get total-revenue t2)) tier1 tier2)
        })
        ERR-ANALYTICS-NOT-FOUND
      )
      ERR-ANALYTICS-NOT-FOUND
    )
  )
)

(define-read-only (get-peak-sales-day (event-id uint))
  (match (map-get? event-analytics event-id)
    analytics (ok {
      peak-block: (get peak-sales-block analytics),
      peak-daily-sales: (get peak-daily-sales analytics),
      first-sale-block: (get first-sale-block analytics),
      sellout-block: (get sellout-block analytics)
    })
    ERR-ANALYTICS-NOT-FOUND
  )
)

(define-public (create-waitlist
  (event-id uint)
  (max-size uint)
  (priority-window-blocks uint)
)
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (waitlist-id (var-get next-waitlist-id))
  )
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (is-none (map-get? event-waitlists event-id)) ERR-AUCTION-EXISTS)
    (asserts! (> max-size u0) ERR-INVALID-PRICE)
    (asserts! (> priority-window-blocks u0) ERR-INVALID-PRICE)
    (map-set waitlists waitlist-id
      {
        event-id: event-id,
        max-size: max-size,
        current-size: u0,
        priority-window-blocks: priority-window-blocks,
        active: true,
        created-block: stacks-block-height
      }
    )
    (map-set event-waitlists event-id waitlist-id)
    (var-set next-waitlist-id (+ waitlist-id u1))
    (ok waitlist-id)
  )
)

(define-public (join-waitlist (event-id uint))
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (waitlist-id (unwrap! (map-get? event-waitlists event-id) ERR-BUNDLE-NOT-FOUND))
    (waitlist (unwrap! (map-get? waitlists waitlist-id) ERR-BUNDLE-NOT-FOUND))
  )
    (asserts! (get active waitlist) ERR-BUNDLE-INACTIVE)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    (asserts! (< (get current-size waitlist) (get max-size waitlist)) ERR-WAITLIST-FULL)
    (asserts! (is-none (map-get? waitlist-entries {waitlist-id: waitlist-id, user: tx-sender})) ERR-ALREADY-OWNED)
    (let ((new-position (+ (get current-size waitlist) u1)))
      (map-set waitlist-entries
        {waitlist-id: waitlist-id, user: tx-sender}
        {
          position: new-position,
          joined-block: stacks-block-height,
          notified: false,
          priority-expires: u0
        }
      )
      (map-set waitlists waitlist-id
        (merge waitlist
          {
            current-size: new-position
          }
        )
      )
      (ok new-position)
    )
  )
)

(define-public (grant-priority-access
  (event-id uint)
  (user principal)
)
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (waitlist-id (unwrap! (map-get? event-waitlists event-id) ERR-BUNDLE-NOT-FOUND))
    (waitlist (unwrap! (map-get? waitlists waitlist-id) ERR-BUNDLE-NOT-FOUND))
    (entry (unwrap! (map-get? waitlist-entries {waitlist-id: waitlist-id, user: user}) ERR-NOT-ON-WAITLIST))
    (priority-window (get priority-window-blocks waitlist))
  )
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (asserts! (get active waitlist) ERR-BUNDLE-INACTIVE)
    (asserts! (not (get notified entry)) ERR-ALREADY-OWNED)
    (let ((expires-block (+ stacks-block-height priority-window)))
      (map-set priority-access
        {event-id: event-id, user: user}
        {
          granted-block: stacks-block-height,
          expires-block: expires-block,
          used: false
        }
      )
      (map-set waitlist-entries
        {waitlist-id: waitlist-id, user: user}
        (merge entry
          {
            notified: true,
            priority-expires: expires-block
          }
        )
      )
      (ok expires-block)
    )
  )
)

(define-public (purchase-with-priority
  (event-id uint)
  (seat-number (string-ascii 16))
  (tier (string-ascii 16))
)
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (access (unwrap! (map-get? priority-access {event-id: event-id, user: tx-sender}) ERR-NO-PRIORITY-ACCESS))
    (ticket-price (get base-price event))
  )
    (asserts! (not (get used access)) ERR-ALREADY-USED)
    (asserts! (> (get expires-block access) stacks-block-height) ERR-WAITLIST-EXPIRED)
    (asserts! (get active event) ERR-EVENT-NOT-FOUND)
    (asserts! (> (get date event) stacks-block-height) ERR-EVENT-ENDED)
    (try! (stx-transfer? ticket-price tx-sender (get organizer event)))
    (let ((ticket-id-result (try! (mint-ticket event-id seat-number tier tx-sender))))
      (map-set priority-access
        {event-id: event-id, user: tx-sender}
        (merge access { used: true })
      )
      (record-ticket-sale-analytics event-id ticket-price tier false)
      (ok ticket-id-result)
    )
  )
)

(define-public (leave-waitlist (event-id uint))
  (let (
    (waitlist-id (unwrap! (map-get? event-waitlists event-id) ERR-BUNDLE-NOT-FOUND))
    (waitlist (unwrap! (map-get? waitlists waitlist-id) ERR-BUNDLE-NOT-FOUND))
    (entry (unwrap! (map-get? waitlist-entries {waitlist-id: waitlist-id, user: tx-sender}) ERR-NOT-ON-WAITLIST))
  )
    (map-delete waitlist-entries {waitlist-id: waitlist-id, user: tx-sender})
    (map-set waitlists waitlist-id
      (merge waitlist
        {
          current-size: (- (get current-size waitlist) u1)
        }
      )
    )
    (ok true)
  )
)

(define-public (close-waitlist (event-id uint))
  (let (
    (event (unwrap! (map-get? events event-id) ERR-EVENT-NOT-FOUND))
    (waitlist-id (unwrap! (map-get? event-waitlists event-id) ERR-BUNDLE-NOT-FOUND))
    (waitlist (unwrap! (map-get? waitlists waitlist-id) ERR-BUNDLE-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get organizer event)) ERR-NOT-AUTHORIZED)
    (map-set waitlists waitlist-id
      (merge waitlist { active: false })
    )
    (ok true)
  )
)

(define-read-only (get-waitlist (waitlist-id uint))
  (map-get? waitlists waitlist-id)
)

(define-read-only (get-event-waitlist (event-id uint))
  (match (map-get? event-waitlists event-id)
    waitlist-id (map-get? waitlists waitlist-id)
    none
  )
)

(define-read-only (get-waitlist-position (event-id uint) (user principal))
  (match (map-get? event-waitlists event-id)
    waitlist-id (match (map-get? waitlist-entries {waitlist-id: waitlist-id, user: user})
      entry (some (get position entry))
      none
    )
    none
  )
)

(define-read-only (get-priority-access (event-id uint) (user principal))
  (map-get? priority-access {event-id: event-id, user: user})
)

(define-read-only (has-valid-priority (event-id uint) (user principal))
  (match (map-get? priority-access {event-id: event-id, user: user})
    access (and
      (not (get used access))
      (> (get expires-block access) stacks-block-height)
    )
    false
  )
)

(define-read-only (get-waitlist-entry (waitlist-id uint) (user principal))
  (map-get? waitlist-entries {waitlist-id: waitlist-id, user: user})
)
