# 🎫 NFT Ticketing for Events

A blockchain-based ticketing system that issues event tickets as NFTs, featuring anti-scalping mechanisms and transparent resale controls.

## 🌟 Features

- **🎟️ NFT Tickets**: Event tickets issued as non-fungible tokens with unique metadata
- **🚫 Anti-Scalping**: Price ceilings and resale limits to prevent ticket scalping
- **🔒 Secure Transfer**: Transparent and fraud-proof ticket transfers
- **📊 Event Management**: Complete event lifecycle management for organizers
- **✅ Ticket Validation**: Token-gated entry system for venues
- **💰 Controlled Resale**: Configurable resale permissions and price limits

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
git clone https://github.com/your-username/NFT-Ticketing-for-Events.git
cd NFT-Ticketing-for-Events
clarinet check
```

## 📝 Contract Functions

### 🎪 Event Management

#### Create Event
```clarity
(create-event 
  "Concert Name" 
  "Madison Square Garden" 
  u1234567890     ; event date (block height)
  u1000           ; max tickets
  u50000000       ; base price (microSTX)
  u100000000      ; price ceiling (microSTX)
  true            ; resale allowed
  u3              ; max resales per ticket
)
```

#### Purchase Ticket
```clarity
(purchase-ticket 
  u1              ; event-id
  "A-15"          ; seat number
  "VIP"           ; tier
)
```

### 🎫 Ticket Operations

#### Resell Ticket
```clarity
(resell-ticket 
  u1              ; ticket-id
  u75000000       ; new price (microSTX)
  'SP1EXAMPLE...  ; buyer principal
)
```

#### Use Ticket
```clarity
(use-ticket u1)   ; ticket-id
```

### 📊 Read-Only Functions

#### Check Ticket Status
```clarity
(is-ticket-valid u1)        ; returns true/false
(can-resell-ticket u1)      ; returns true/false
(get-max-resale-price u1)   ; returns price ceiling
```

#### Get Information
```clarity
(get-event u1)              ; event details
(get-ticket u1)             ; ticket details
(get-event-ticket-count u1) ; tickets sold for event
```

## 🎯 Use Cases

### For Event Organizers 🎭
- Create events with customizable anti-scalping rules
- Set price ceilings to prevent excessive markup
- Control resale permissions and limits
- Monitor ticket sales and usage in real-time

### For Ticket Buyers 🎟️
- Purchase authentic tickets as NFTs
- Resell tickets within platform guidelines
- Verify ticket authenticity before events
- Transfer tickets securely to others

### For Venues 🏟️
- Validate tickets using blockchain verification
- Prevent counterfeit ticket entry
- Access real-time attendance data
- Integrate with existing access control systems

## 🔧 Technical Details

### Smart Contract Architecture

- **Token Standard**: Custom NFT implementation
- **Anti-Scalping**: Built-in price ceiling enforcement
- **Resale Tracking**: Automatic resale count monitoring
- **Event Lifecycle**: Complete event management from creation to completion

### Security Features

- ✅ Owner-only event management
- ✅ Price ceiling enforcement
- ✅ Resale limit controls
- ✅ Ticket usage tracking
- ✅ Event date validation

## 🧪 Testing

Run the test suite:

```bash
npm install
npm test
```

## 📊 Contract Data

### Events Map
```clarity
{
  name: string-ascii 64,
  venue: string-ascii 64,
  date: uint,
  organizer: principal,
  max-tickets: uint,
  base-price: uint,
  price-ceiling: uint,
  resale-allowed: bool,
  max-resales: uint,
  active: bool
}
```

### Tickets Map
```clarity
{
  event-id: uint,
  seat-number: string-ascii 16,
  tier: string-ascii 16,
  original-price: uint,
  current-price: uint,
  resale-count: uint,
  used: bool,
  owner: principal
}
```

## 🚨 Error Codes

| Code | Description |
|------|-------------|
| 101  | Not authorized |
| 102  | Ticket not found |
| 103  | Event not found |
| 104  | Already owned |
| 105  | Invalid price |
| 106  | Resale not allowed |
| 107  | Price ceiling exceeded |
| 108  | Event ended |
| 109  | Ticket already used |
| 110  | Insufficient payment |

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🎉 Impact

- **🛡️ Eliminates** counterfeit tickets through blockchain verification
- **📉 Reduces** scalping through smart contract enforcement
- **🔍 Ensures** transparent ticketing systems
- **💎 Benefits** both fans and organizers with fair pricing
- **🚀 Enables** new business models for event ticketing

---

Built with ❤️ using Clarity and Stacks blockchain
