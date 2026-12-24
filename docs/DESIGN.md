# 🎨 Design — FBI Intelligence App

## Design Philosophy

- **Dark-First**: Default dark theme (AMOLED black) — eyes par kam strain, professional look
- **Information Dense**: Ek screen par maximum useful data, minimal whitespace waste
- **One-Tap Actions**: Har important action 1-2 tap mein accessible
- **FBI/OSINT Aesthetic**: Military-style typography, muted accent colors, sharp edges

---

## Color Palette

```
Primary Background :  #0D0D0D  (Deep Black)
Surface            :  #1A1A1A  (Card Background)
Surface Variant    :  #252525  (Elevated Surface)
Primary Accent     :  #00E5FF  (Cyan — search highlights, links)
Danger/Alert       :  #FF1744  (Red — kingpin, burner, anomaly alerts)
Warning            :  #FF9100  (Orange — watchlist collision, medium risk)
Success            :  #00E676  (Green — verified, match found, low risk)
Text Primary       :  #FFFFFF  (White)
Text Secondary     :  #B0B0B0  (Gray)
Text Disabled      :  #666666  (Dark Gray)
Graph Node Default :  #42A5F5  (Blue)
Graph Node Kingpin :  #FF1744  (Red — pulsating)
Graph Node Suspect :  #FF9100  (Orange — watchlist flagged)
Graph Edge Default :  #555555  (Gray line)
Graph Edge Strong  :  #00E5FF  (Cyan — direct link)
Graph Edge Hypo    :  #FFFFFF  (White dotted — hypothesis)
Graph Edge Weak    :  #888888  (Light gray — indirect link)
AI Predicted       :  #7C4DFF  (Purple — AI predicted link)
Financial Flow     :  #00BFA5  (Teal — money flow)
Digital Footprint  :  #FF4081  (Pink — digital/social links)
Security Lock      :  #69F0AE  (Mint — security active)
Security Breach    :  #FF5252  (Bright Red — breach/tamper)
```

---

## Typography

| Use | Font | Size | Weight |
|-----|------|------|--------|
| App Title | JetBrains Mono | 24sp | Bold |
| Screen Title | Inter | 20sp | SemiBold |
| Card Title (Name) | Inter | 18sp | Bold |
| Body Text | Inter | 14sp | Regular |
| Label/Tag | JetBrains Mono | 12sp | Medium |
| Tiny Metadata | Inter | 11sp | Light |
| Alert Badge | JetBrains Mono | 12sp | Bold |

---

## Screen Designs

### 1. 🔐 Lock Screen

```
┌─────────────────────────────┐
│                             │
│         🔍 F.B.I.           │
│   Field-Based Intelligence  │
│                             │
│      ┌─┐ ┌─┐ ┌─┐ ┌─┐      │
│      │ │ │ │ │ │ │ │       │
│      └─┘ └─┘ └─┘ └─┘      │
│       Enter PIN             │
│                             │
│    [👆 Use Fingerprint]     │
│                             │
│  ┌─┐ ┌─┐ ┌─┐               │
│  │1│ │2│ │3│               │
│  └─┘ └─┘ └─┘               │
│  ┌─┐ ┌─┐ ┌─┐               │
│  │4│ │5│ │6│               │
│  └─┘ └─┘ └─┘               │
│  ┌─┐ ┌─┐ ┌─┐               │
│  │7│ │8│ │9│               │
│  └─┘ └─┘ └─┘               │
│      ┌─┐                    │
│      │0│                    │
│      └─┘                    │
│                             │
│  🛡️ Self-Destruct: 29d left │
│  🔒 Tamper Detection: ON     │
└─────────────────────────────┘
```

### 2. 🔍 Search Screen (Main Screen)

```
┌─────────────────────────────┐
│ ┌─────────────────────────┐ │
│ │ 🔍 Search name, mobile, │ │
│ │    email, ID...         │ │
│ └─────────────────────────┘ │
│                             │
│ [Delhi] [Jio] [110001-110X] │ ← Filter Chips
│                             │
│ ┌─────────────────────────┐ │
│ │ 🔄 Batch [100 numbers]  │ │ ← Batch Search Tab
│ │ ↩ Reverse Search        │ │ ← Reverse Search Tab
│ │ ✨ Cross-Field Smart    │ │
│ │ 🕐 Recent / ⭐ Saved     │ │
│ └─────────────────────────┘ │
│                             │
│ ┌─────────────────────────┐ │
│ │ 👤 Rajesh Kumar          │ │
│ │ 📱 9876543210 (Jio)      │ │
│ │ 📍 Saket, Delhi - 110017 │ │
│ │ 👨 Father: Ram Kumar     │ │
│ │ ─────────────────────── │ │
│ │ [View] [Graph] [📌 Pin]  │ │
│ └─────────────────────────┘ │
│                             │
│ Showing 50 of 12,847 results│
│ ⏱️ queried across shards    │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │ ← Bottom Nav
│Search Graph  Map  Cases  Set │
└─────────────────────────────┘
```

### 3. 🔄 Reverse Search Screen

```
┌─────────────────────────────┐
│ ← Back     [📍 Address]     │
│                             │
│ ┌─────────────────────────┐ │
│ │ Search: Address / Father│ │
│ │     / Email → ALL       │ │
│ └─────────────────────────┘ │
│                             │
│ ┌─────────────────────────┐ │
│ │ 📍 Block-52, Aali       │ │
│ │   Village, Delhi-110019 │ │
│ │                         │ │
│ │ 7 persons found at this │ │
│ │ address:                │ │
│ │                         │ │
│ │ 👤 Rajesh Kumar         │ │
│ │   📱 9876543210         │ │
│ │                         │ │
│ │ 👤 Priya Kumar          │ │
│ │   📱 9876543211         │ │
│ │                         │ │
│ │ 👤 Amit Kumar           │ │
│ │   📱 9876543212         │ │
│ │   ... 4 more            │ │
│ └─────────────────────────┘ │
│                             │
│ Use Case: Safe house        │
│ detection — kitne log ek    │ │
│ address par registered?     │ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 4. 👤 Profile Screen (Record Detail)

```
┌─────────────────────────────┐
│ ← Back          [✏️] [📤]   │
│                             │
│ ┌─────────────────────────┐ │
│ │      👤                  │ │
│ │  RAJESH KUMAR            │ │
│ │  Identity Score: 72% ⚠️  │ │
│ │  Duplicate Prob: 85%     │ │
│ └─────────────────────────┘ │
│                             │
│ ▸ PERSONAL                  │
│   Name:     Rajesh Kumar    │
│   Father:   Ram Kumar       │
│   Mother:   Sunita Devi     │
│   DOB:      1985-03-15      │
│   Gender:   Male            │
│                             │
│ ▸ TELECOM                   │
│   Primary:  9876543210 (Jio)│
│   Alt:      9123456789      │
│   WhatsApp: 9876543210      │
│   Truecaller: "Raju Bhai"   │
│                             │
│ ▸ ADDRESS                   │
│   Block-52, Aali Village    │
│   South Delhi - 110019      │
│   [🗺️ Show on Map]          │
│                             │
│ ▸ GOVERNMENT IDs            │
│   Aadhaar:  XXXX-XXXX-4521  │
│   PAN:      ABCDE1234F      │
│   Voter ID: DL/04/123/456   │
│                             │
│ ▸ SOCIAL MEDIA              │
│   Insta:    @rajesh_k85     │
│   FB:       fb.com/rajeshk  │
│   Telegram: @raju_delhi     │
│                             │
│ ▸ FINANCIAL                 │
│   UPI:      9876543210@ybl  │
│   Bank:     SBI (SBIN00012) │
│                             │
│ ▸ AI INSIGHTS               │
│   ⚠️ Anomaly: 23 SIMs       │
│   ⚠️ Identity Rotation: 4×  │
│   🔮 Predicted Link: 78%    │
│                             │
│ ▸ LINKED RECORDS (3)        │
│   🔗 Same Alt → Suresh K.   │
│   🔗 Same Addr → Priya K.   │
│   🔗 Same Father → Amit K.  │
│                             │
│ [🕸️ Full Graph] [📋 Dossier]│
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 5. 🕸️ Graph Screen

```
┌─────────────────────────────┐
│ ← Back    Hops: [1][2][3]   │
│                             │
│ [🏘️ Community] [⏱️ Temporal]│
│ [🔄 Compare] [👁️ Ego Net]   │
│                             │
│      ○ Priya K.             │
│       \                     │
│        \  SAME_ADDR         │
│         \                   │
│   ○──────●──────○           │
│ Suresh  RAJESH   Amit K.    │
│ SHARED  (center) SAME_      │
│ _ALT     🔴      FATHER     │
│           |                 │
│           | SHARED_PHONE    │
│           |                 │
│           ○                 │
│        Unknown              │
│        9111111111           │
│        ⚠️ WATCHLIST HIT     │
│                             │
│ ┌─────────────────────────┐ │
│ │ 🚨 COLLISION ALERT       │ │
│ │ Node "9111111111" matches│ │
│ │ Watchlist: "Suspect X"   │ │
│ │ Distance: 1 hop          │ │
│ └─────────────────────────┘ │
│                             │
│ Legend:                     │
│ 🔴 Kingpin  ⚠️ Watchlist    │
│ ── Strong   ┈┈ Hypothesis  │
│                             │
│ [📸 Screenshot] [🔗 Share]   │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 6. 🕸️ Graph — Community Detection View

```
┌─────────────────────────────┐
│ ← Back     [Louvain Algo]   │
│                             │
│ ┌─────────────────────────┐ │
│ │  Communities Found: 4   │ │
│ │                         │ │
│ │  🔵 Delhi South Family  │ │
│ │     Network (23 nodes)  │ │
│ │                         │ │
│ │  🟢 Lucknow Business    │ │
│ │     Circle (15 nodes)   │ │
│ │                         │ │
│ │  🔴 Cross-state SIM     │ │
│ │     Network (8 nodes)   │ │
│ │     ⚠️ HIGH RISK        │ │
│ │                         │ │
│ │  🟡 Isolated Cluster    │ │
│ │     (4 nodes)           │ │
│ │                         │ │
│ │  🌉 Bridge Nodes: 3     │ │
│ │     (highlighted)       │ │
│ └─────────────────────────┘ │
│                             │
│ [📊 Community Stats]        │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 7. 🕸️ Graph — Temporal Graph View

```
┌─────────────────────────────┐
│ ← Back   [2018────2024]     │
│                             │
│        [▶ Play Animation]   │
│                             │
│   2018: 3 connections       │
│   Delhi only                │
│        │                    │
│   2020: 7 connections ⚠️    │
│   Delhi + UP (2× growth)    │
│        │                    │
│   2022: 15 connections      │
│   Multi-state               │
│        │                    │
│   2024: 22 connections      │
│   PAN India                 │
│                             │
│ Insight: Sudden growth      │
│ in 2020 — new business?     │
│                             │
│ [Export Timeline]           │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 8. 🕸️ Graph — Graph Comparison Overlay

```
┌─────────────────────────────┐
│ ← Back   [Case A] [Case B]  │
│                             │
│ ┌─────────────────────────┐ │
│ │  Case A: 45 nodes       │ │
│ │  Case B: 38 nodes       │ │
│ │                         │ │
│ │  ┌ COMMON NODES: 6     │ │
│ │  ┌ 9111111111 (both)    │ │
│ │  ┌ MG Road, Lucknow     │ │
│ │  ┌ Mohammad Ismail      │ │
│ │  ┌ Same pincode         │ │
│ │                         │ │
│ │  Verdict: CONNECTED     │ │
│ │  through 6 common points│ │
│ └─────────────────────────┘ │
│                             │
│ [View Overlay Graph]        │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 9. 🤖 AI/ML — Predictive Link Analysis

```
┌─────────────────────────────┐
│ ← Back    [GNN Offline]     │
│                             │
│ ┌─────────────────────────┐ │
│ │  Predicted Links        │ │
│ │                         │ │
│ │  Rajesh Kumar ──── Suresh│ │
│ │  Sharma            Sharma│ │
│ │                         │ │
│ │  No direct link, BUT:   │ │
│ │  → Same alt circle      │ │
│ │  → Similar father name  │ │
│ │  → Adjacent pincode     │ │
│ │                         │ │
│ │  🔮 Probability: 78%    │ │
│ │  ⚡ Verify this link?   │ │
│ └─────────────────────────┘ │
│                             │
│ [Add to Graph] [Dismiss]    │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 10. 🤖 AI/ML — Anomaly Detection Dashboard

```
┌─────────────────────────────┐
│ ← Back   [Auto-Flag]        │
│                             │
│ ┌─────────────────────────┐ │
│ │  ⚠️ ANOMALIES DETECTED   │ │
│ │                         │ │
│ │  🔴 Number Hoarding     │ │
│ │     Ravi Gupta — 23 SIMs│ │
│ │                         │ │
│ │  🟡 Address Impossible  │ │
│ │     Amit Shah — 800km   │ │
│ │     apart, same date    │ │
│ │                         │ │
│ │  🔴 Identity Rotation   │ │
│ │     9876543210 — 4 names│ │
│ │                         │ │
│ │  🟡 Hub Address         │ │
│ │     B-52, Sector 18     │ │
│ │     Noida — 47 people   │ │
│ └─────────────────────────┘ │
│                             │
│ [Review All] [Export List]  │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 11. 🤖 AI/ML — Face Recognition (Offline)

```
┌─────────────────────────────┐
│ ← Back      [📸 Camera]     │
│                             │
│ ┌─────────────────────────┐ │
│ │                         │ │
│ │      [ CAMERA VIEW ]    │ │
│ │                         │ │
│ │      [📷 CAPTURE]       │ │
│ │                         │ │
│ └─────────────────────────┘ │
│                             │
│ ┌─────────────────────────┐ │
│ │  Face Matched: 92%      │ │
│ │                         │ │
│ │  👤 Rajesh Kumar        │ │
│ │  📱 9876543210          │ │
│ │  📄 Record #456789      │ │
│ │                         │ │
│ │  [Attach to Case]       │ │
│ │  [Auto-Link Graph]      │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 12. 🤖 AI/ML — NER (Named Entity Recognition)

```
┌─────────────────────────────┐
│ ← Back      [📋 Paste]      │
│                             │
│ ┌─────────────────────────┐ │
│ │  Paste raw text here... │ │
│ │                         │ │
│ │  "Kal Rajesh Kumar ka    │ │
│ │   phone aaya tha...      │ │
│ │   Aadhaar: 1234-5678...  │ │
│ │   PAN: ABCDE1234F        │ │
│ └─────────────────────────┘ │
│                             │
│ ┌─────────────────────────┐ │
│ │  Auto-Extracted:        │ │
│ │                         │ │
│ │  👤 Name: Rajesh Kumar  │ │
│ │  📱 Mobile: 9876543210  │ │
│ │  📍 Address: Sector 18  │ │
│ │     Noida               │ │
│ │  🆔 Aadhaar: 1234-…4521 │ │
│ │  🆔 PAN: ABCDE1234F     │ │
│ │                         │ │
│ │  [Search All] [Add to   │ │
│ │   Case] [Create Record] │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 13. 📞 CDR Analysis Screen

```
┌─────────────────────────────┐
│ ← Back    [Import CDR CSV]  │
│                             │
│ ┌─────────────────────────┐ │
│ │  📊 Top 10 Called       │ │
│ │     1. 9876543210 — 45  │ │
│ │     2. 9123456789 — 32  │ │
│ │     ...                 │ │
│ │                         │ │
│ │  📊 Call Frequency      │ │
│ │     Morning: 60% ██████ │ │
│ │     Afternoon: 20% ░░██ │ │
│ │     Night: 20% ⚠️       │ │
│ │     Unusual: 2am daily  │ │
│ │                         │ │
│ │  🕸️ CDR Network Graph   │ │
│ │     [View Graph]        │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 14. 📞 SIM Swap Detection Timeline

```
┌─────────────────────────────┐
│ ← Back   [Timeline View]    │
│                             │
│ ┌─────────────────────────┐ │
│ │  📱 9876543210          │ │
│ │                         │ │
│ │  Jan 2022  Rajesh Kumar │ │
│ │        Jio              │ │
│ │        ✅               │ │
│ │                         │ │
│ │  Mar 2022 ⚠️ Raju K.    │ │
│ │        Owner changed    │ │
│ │                         │ │
│ │  Jun 2022 ⚠️ Airtel     │ │
│ │        Number ported    │ │
│ │                         │ │
│ │  Sep 2022 ⚠️ Mumbai     │ │
│ │        Address changed  │ │
│ │                         │ │
│ │  🚨 SIM SWAP SUSPECTED  │ │
│ │     3 changes in 8mo    │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 15. 📞 IMEI Device Tracking

```
┌─────────────────────────────┐
│ ← Back    [IMEI Lookup]     │
│                             │
│ ┌─────────────────────────┐ │
│ │  IMEI: 35267080XXXXXXX  │ │
│ │  Device: Samsung A14    │ │
│ │                         │ │
│ │  Linked Numbers:        │ │
│ │                         │ │
│ │  2022: 9876543210       │ │
│ │     Rajesh Kumar        │ │
│ │  2023: 9123456789       │ │
│ │     Amit Singh ← Diff   │ │
│ │     person              │ │
│ │  2024: 9555555555       │ │
│ │     Unknown             │ │
│ │                         │ │
│ │  💡 Insight: Phone used │ │
│ │     by 3 different      │ │
│ │     people              │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 16. 💰 UPI Transaction Flow Graph

```
┌─────────────────────────────┐
│ ← Back   [UPI Flow View]    │
│                             │
│ ┌─────────────────────────┐ │
│ │                         │ │
│ │   Rajesh (9876@ybl)     │ │
│ │     │ ₹50,000           │ │
│ │     ▼                   │ │
│ │   Amit (amit@okaxis)    │ │
│ │     ├──₹25,000→ Unknown │ │
│ │     └──₹20,000→ Suresh  │ │
│ │     │                   │ │
│ │   Suresh ←──₹30,000─────┘ │
│ │     ← CIRCULAR! ⚠️      │ │
│ │                         │ │
│ │   Priya ←──₹10,000──────┘ │
│ │                         │ │
│ │  🚨 Circular Transaction│ │
│ │  🚨 Cash Funnel Alert   │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 17. 💰 Money Mule Detection

```
┌─────────────────────────────┐
│ ← Back   [Mule Patterns]    │
│                             │
│ ┌─────────────────────────┐ │
│ │  Type 1 — Funnel Account│ │
│ │     50 accounts → 1     │ │
│ │     → 1 withdrawal      │ │
│ │     ⚠️ Alert            │ │
│ │                         │ │
│ │  Type 2 — Layering      │ │
│ │     A→B→C→D→E (5 hops)  │ │
│ │     ⚠️ Alert            │ │
│ │                         │ │
│ │  Type 3 — Smurfing      │ │
│ │     15 txns < ₹10,000   │ │
│ │     ⚠️ Alert            │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 18. 💰 Benami Network Finder

```
┌─────────────────────────────┐
│ ← Back   [Benami Scan]      │
│                             │
│ ┌─────────────────────────┐ │
│ │  Rajesh Kumar (Age 25)  │ │
│ │  Student                │ │
│ │                         │ │
│ │  → 3 Bank accounts      │ │
│ │     ₹85 Lakh balance    │ │
│ │  → 2 Vehicles (BMW,     │ │
│ │     Fortuner)           │ │
│ │  → GST ₹2 Cr turnover   │ │
│ │  → Father: Daily wage   │ │
│ │     worker              │ │
│ │                         │ │
│ │  ⚠️ BENAMI ALERT        │ │
│ │  Score: 94%             │ │
│ │                         │ │
│ │  Predicted Owner:       │ │
│ │  Suresh Agarwal         │ │
│ │  (2-hop connection)     │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 19. 🌐 Digital — Username Correlation

```
┌─────────────────────────────┐
│ ← Back   [Username Search]  │
│                             │
│ ┌─────────────────────────┐ │
│ │  Input: @rajesh_k85     │ │
│ │                         │ │
│ │  Instagram:  ✅ Found   │ │
│ │  Twitter/X:  ✅ Found   │ │
│ │  Telegram:   ✅ Found   │ │
│ │  GitHub:     ✅ Found   │ │
│ │  LinkedIn:   ⚠️ Possible│ │
│ │                         │ │
│ │  Email: rajesh.k85@…    │ │
│ │  Matches: 3 records     │ │
│ │  Likely same person     │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 20. 🌐 Digital — Email Breach Database

```
┌─────────────────────────────┐
│ ← Back   [Breach Lookup]    │
│                             │
│ ┌─────────────────────────┐ │
│ │  Search: rajesh@…com    │ │
│ │                         │ │
│ │  ⚠️ Found in 3 breaches │ │
│ │                         │ │
│ │  2019: LinkedIn         │ │
│ │     email + password    │ │
│ │  2020: BigBasket        │ │
│ │     email + phone + addr│ │
│ │  2021: MobiKwik         │ │
│ │     email + Aadhaar +   │ │
│ │     PAN                 │ │
│ │                         │ │
│ │  ⚠️ Data widely         │ │
│ │     compromised         │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 21. 🌐 Digital — Device Fingerprint Tracker

```
┌─────────────────────────────┐
│ ← Back   [Device History]   │
│                             │
│ ┌─────────────────────────┐ │
│ │  Rajesh Kumar           │ │
│ │                         │ │
│ │  2020: OnePlus 7T       │ │
│ │     Android 10 — Delhi  │ │
│ │                         │ │
│ │  2021: Samsung A52      │ │
│ │     Android 11 — Lucknow│ │
│ │                         │ │
│ │  2022: iPhone 13 ⚠️     │ │
│ │     iOS 16 — Mumbai     │ │
│ │     Big upgrade         │ │
│ │                         │ │
│ │  2023: iPhone 13 ⚠️     │ │
│ │     iOS 17 — Dubai      │ │
│ │     International!      │ │
│ │                         │ │
│ │  Insight: Income jump   │ │
│ │     + moved abroad      │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 22. 👥 Team — Multi-User P2P Sync

```
┌─────────────────────────────┐
│ ← Back   [WiFi Direct]      │
│                             │
│ ┌─────────────────────────┐ │
│ │  Phone A ←──→ Phone B   │ │
│ │            │            │ │
│ │            └──→ Phone C │ │
│ │                         │ │
│ │  Sync:                  │ │
│ │  ✅ Case boards         │ │
│ │  ✅ Watchlist           │ │
│ │  ✅ Search logs         │ │
│ │  ✅ CRDT merge          │ │
│ │  ✅ AES-256 encrypted   │ │
│ │                         │ │
│ │  Status: Connected (3)  │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 23. 👥 Team — Role-Based Access

```
┌─────────────────────────────┐
│ ← Back   [User Roles]       │
│                             │
│ ┌─────────────────────────┐ │
│ │  Admin: Full access     │ │
│ │     All features        │ │
│ │                         │ │
│ │  Analyst: Search +      │ │
│ │     Graph + Cases       │ │
│ │     No delete           │ │
│ │                         │ │
│ │  Viewer: Read only      │ │
│ │     Search + Profile    │ │
│ │                         │ │
│ │  Current User: Admin    │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 24. 👥 Team — Activity Log (Audit Trail)

```
┌─────────────────────────────┐
│ ← Back   [Audit Trail]      │
│                             │
│ ┌─────────────────────────┐ │
│ │  🔍 14:23 Alpha searched│ │
│ │     "9876543210"        │ │
│ │  📌 14:25 Alpha pinned  │ │
│ │     "Rajesh K." to #7   │ │
│ │  🔍 14:30 Beta searched │ │
│ │     "Block 52 Aali"     │ │
│ │  ✏️ 14:32 Beta edited   │ │
│ │     Record #456         │ │
│ │  🚨 14:35 COLLISION     │ │
│ │     Alpha's search hit  │ │
│ │     Beta's watchlist    │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 25. 🎯 Field Ops — Geofence Alert

```
┌─────────────────────────────┐
│ ← Back   [Geofence Setup]   │
│                             │
│ ┌─────────────────────────┐ │
│ │                         │ │
│ │      [ MAP VIEW ]       │ │
│ │                         │ │
│ │     📍 Noida Sec 18     │ │
│ │    ╱ ╲ 2km radius       │ │
│ │   📍📍 2 suspects       │ │
│ │                         │ │
│ │  Alert when:            │ │
│ │  → New record in area   │ │
│ │  → Watchlisted person   │ │
│ │     in geofence         │ │
│ │  → 2 suspects same area │ │
│ └─────────────────────────┘ │
│                             │
│ 🚨 Amit within 1.2km of    │
│     Geofence #3             │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 26. 🎯 Field Ops — Proximity Alert

```
┌─────────────────────────────┐
│ ← Back   [Proximity Watch]  │
│                             │
│ ┌─────────────────────────┐ │
│ │  Suspect A: Delhi       │ │
│ │  Suspect B: Lucknow     │ │
│ │                         │ │
│ │  Alert when both have:  │ │
│ │  → Same pincode         │ │
│ │  → Same telecom circle  │ │
│ │  → Common 3rd party     │ │
│ │                         │ │
│ │  🚨 Both connected in   │ │
│ │     Pincode 226001      │ │
│ │     Possible meeting!   │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 27. 🎯 Field Ops — Voice-to-Text Field Notes

```
┌─────────────────────────────┐
│ ← Back      [🎤 Record]     │
│                             │
│ ┌─────────────────────────┐ │
│ │                         │ │
│ │     🎤 RECORDING…       │ │
│ │     00:45               │ │
│ │                         │ │
│ │     [⏹️ STOP]           │ │
│ │                         │ │
│ └─────────────────────────┘ │
│                             │
│ ┌─────────────────────────┐ │
│ │  Auto-Extracted:        │ │
│ │                         │ │
│ │  📍 Location: Block 52  │ │
│ │  🏠 Blue gate, 2-floor  │ │
│ │  🏪 Sharma General Store│ │
│ │  🚗 UP42 AB 1234        │ │
│ │                         │ │
│ │  [Attach to Record]     │ │
│ │  [Search Vehicle]       │ │
│ │  [Pin on Map]           │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 28. 📊 Intelligence Dashboard

```
┌─────────────────────────────┐
│ ← Back   [Dashboard]        │
│                             │
│ ┌─────────────────────────┐ │
│ │  📊 FBI DASHBOARD       │ │
│ │                         │ │
│ │  Total Records: 1.78B   │ │
│ │  Searches Today: 247    │ │
│ │  Active Cases: 12       │ │
│ │  Watchlist Hits: 3 🚨   │ │
│ │                         │ │
│ │  ┌Top States┐ ┌Operators┐│ │
│ │  │1. UP 34%│ │1. Jio 42%││ │
│ │  │2. MH 18%│ │2. Airtel ││ │
│ │  │3. DL 12%│ │3. Vi 15% ││ │
│ │  └─────────┘ └─────────┘│ │
│ │                         │ │
│ │  🔴 5 Hoarders          │ │
│ │  🟡 12 Address Imp.     │ │
│ │  🟢 3 Identity Rot.     │ │
│ │                         │ │
│ │  ▁▂▃▅▇█▇▅▃▂▁ Activity   │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 29. 📊 Reports — Timeline Visualization

```
┌─────────────────────────────┐
│ ← Back   [Life Timeline]    │
│                             │
│ ┌─────────────────────────┐ │
│ │  Rajesh Kumar           │ │
│ │                         │ │
│ │  2015 ── First SIM      │ │
│ │       Jio, Delhi        │ │
│ │     │                   │ │
│ │  2017 ── Second SIM     │ │
│ │       Airtel, Delhi     │ │
│ │     │                   │ │
│ │  2019 ── Alt mobile +   │ │
│ │       Instagram @…      │ │
│ │     │                   │ │
│ │  2020 ── ⚠️ Lucknow     │ │
│ │       Migration!        │ │
│ │     │                   │ │
│ │  2022 ── GST + Vehicle  │ │
│ │     │                   │ │
│ │  2024 ── ⚠️ Mumbai      │ │
│ │       Migration!        │ │
│ │                         │ │
│ │  Insight: 3 migrations  │ │
│ │     in 5 years          │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 30. 📊 Reports — Comparative Analysis

```
┌─────────────────────────────┐
│ ← Back   [Compare 2 Persons]│
│                             │
│ ┌──────────────┬──────────┐│
│ │  SUSPECT A   │ SUSPECT B││
│ ├──────────────┼──────────┤│
│ │ Rajesh K.    │ Suresh S.││
│ │ Age: ~30     │ Age: ~35 ││
│ │ Delhi→Lucknow│ Delhi→Luck││
│ │              │ now      ││
│ │ Jio UP East  │ Jio UP East││
│ │ 3 SIMs       │ 5 SIMs   ││
│ │              │          ││
│ │ COMMON:      │          ││
│ │ ✅ Same pincode│        ││
│ │ ✅ Same alt no │        ││
│ │ ✅ Same circle │        ││
│ │ ✅ Same year   │        ││
│ │              │          ││
│ │ Score: 87%   │ LINKED   ││
│ └──────────────┴──────────┘│
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 31. 🔐 Security — Tamper Detection

```
┌─────────────────────────────┐
│ ← Back   [Security Lock]    │
│                             │
│ ┌─────────────────────────┐ │
│ │  🛡️ Screenshot: BLOCKED │ │
│ │  🛡️ Screen Record: OFF  │ │
│ │  🛡️ Recent Apps: BLANK  │ │
│ │  🛡️ ADB Debug: BLOCKED  │ │
│ │  🛡️ USB Transfer: OFF   │ │
│ │                         │ │
│ │  🚨 Root: NOT DETECTED  │ │
│ │  🚨 Xposed: NOT FOUND   │ │
│ │  🚨 Debugger: NONE      │ │
│ │                         │ │
│ │  Status: SECURE ✅       │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 32. 🔐 Security — Steganography Mode

```
┌─────────────────────────────┐
│                             │
│      🔢 Calculator          │
│                             │
│      123 + 456 =           │
│                             │
│      [8523 =]  ← Secret    │
│                             │
│                             │
│     (Type 8523= to unlock   │
│      FBI hidden mode)       │
│                             │
│                             │
│                             │
└─────────────────────────────┘

→ After secret code:

┌─────────────────────────────┐
│ ← Back      [🔐 Biometric]  │
│                             │
│ ┌─────────────────────────┐ │
│ │      🔍 F.B.I.           │ │
│ │   (Hidden Mode Unlocked) │ │
│ │                         │ │
│ │  [Fingerprint Scan…]    │ │
│ │                         │ │
│ │  ✅ Access Granted      │ │
│ │                         │ │
│ │  [Open Full App]        │ │
│ └─────────────────────────┘ │
│                             │
│ From outside: Kisi ko pata  │
│ nahi chalega ki yeh FBI app │
│ hai                         │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 33. 🔐 Security — Encrypted QR Share

```
┌─────────────────────────────┐
│ ← Back   [Share via QR]     │
│                             │
│ ┌─────────────────────────┐ │
│ │  Select Record → QR     │ │
│ │                         │ │
│ │     [ QR CODE ]         │ │
│ │   (AES-256 encrypted)   │ │
│ │                         │ │
│ │  [📷 Scan QR] [💾 Save] │ │
│ └─────────────────────────┘ │
│                             │
│ Agent B:                    │
│  Open app → Scan QR →       │
│  Decrypt → Import record    │
│                             │
│  ✅ No internet needed      │ │
│  ✅ No file transfer        │ │
│  ✅ No trace left           │ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

### 34. 🔐 Security — Self-Destruct & Dead Man's Switch

```
┌─────────────────────────────┐
│ ← Back   [Auto-Wipe]        │
│                             │
│ ┌─────────────────────────┐ │
│ │  Self-Destruct: 30 days │ │
│ │  Dead Man's Switch: 7d  │ │
│ │                         │ │
│ │  Day 1-29: Normal       │ │
│ │  Day 30: Warning ⚠️     │ │
│ │  Day 31: Auto-wipe      │ │
│ │                         │ │
│ │  Sequence:              │ │
│ │  1. Delete local_edits  │ │
│ │  2. Delete cases.db     │ │
│ │  3. Delete watchlist.db │ │
│ │  4. Overwrite 3×        │ │
│ │  5. Fresh install state │ │
│ └─────────────────────────┘ │
│                             │
│ ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
│ 🔍    🕸️    🗺️    🕵️    ⚙️  │
└─────────────────────────────┘
```

---

## Navigation Flow

```
Lock Screen (PIN / Biometric / Steganography)
    │
    ▼
Search Screen (Home)
    │
    ├── Search Modes: Normal | Batch | Reverse | Cross-Field
    │   Tabs: Recent / Saved / Bookmarks
    │
    ├── Tap Result → Profile Screen
    │       ├── AI Insights (anomaly, duplicate score)
    │       ├── Face Recognition match
    │       ├── Full Graph → Graph Screen
    │       ├── Show on Map → Map Screen
    │       ├── Dossier → PDF Export
    │       ├── Edit → Edit Mode
    │       └── Share via QR → QR Screen
    │
    ├── Bottom Nav "Graph" → Graph Screen
    │       ├── Views: Force-Directed | Community | Temporal
    │       | Comparison | Ego Network
    │       ├── Actions: Screenshot | Share | Pin to Case
    │
    ├── Bottom Nav "Map" → Map Screen
    │       ├── Views: Heatmap | Pins | Geofence | Proximity
    │       ├── Migration Trail
    │       └── Live GPS Pin Drop
    │
    ├── Bottom Nav "Cases" → Case Board List
    │       ├── Shared Case Boards (P2P sync)
    │       ├── Task Assignment
    │       └── Tap Case → Case Board Detail
    │           ├── Activity Log (audit trail)
    │           └── Hypothesis Sandbox
    │
    ├── Bottom Nav "Reports" → Dashboard
    │       ├── Intelligence Dashboard
    │       ├── Anomaly Detection
    │       ├── Timeline Visualization
    │       ├── Comparative Analysis
    │       └── Auto-Generated Intel Report
    │
    ├── Bottom Nav "AI/ML" → AI Tools
    │       ├── Predictive Links
    │       ├── Face Recognition
    │       ├── NER Extraction
    │       └── Duplicate Probability
    │
    └── Bottom Nav "Settings" → Settings Screen
            ├── SSD/SD Path Config
            ├── Encryption Settings
            ├── Biometric + PIN
            ├── Decoy PIN / Panic PIN
            ├── Self-Destruct Timer
            ├── Dead Man's Switch
            ├── Tamper Detection
            ├── Steganography Mode
            ├── Role-Based Access
            ├── Watchlist Manager
            └── About / Logs
```

---

## Animations & Interactions

| Interaction | Animation |
|-------------|-----------|
| Search results load | Staggered fade-in (50ms delay each) |
| Profile card expand | Slide-up with spring physics |
| Graph node appear | Scale 0→1 with bounce |
| Graph edge draw | Animated line draw (200ms) |
| Kingpin highlight | Pulsating red glow (infinite) |
| Watchlist alert | Shake + red flash banner |
| Filter chip toggle | Color morph (200ms ease) |
| Screen transition | Shared element (profile → graph) |
| Map pin drop | Drop from top with bounce |
| Anomaly flag | Pulse red → fade |
| AI predicted link | Purple dashed line draw |
| Temporal graph slider | Smooth scrub with node fade |
| Community detection | Color-cluster expand |
| Voice recording | Waveform visualization |
| QR code generate | Scan line animation |
| Self-destruct countdown | Digital timer pulse |
| Tamper alert | Screen shake + red overlay |