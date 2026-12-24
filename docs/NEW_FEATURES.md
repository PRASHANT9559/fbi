# 🆕 New Features — Jo Abhi FEATURES.md Mein Missing Hain

> Current features = **30** | Proposed new features = **50+** | Total = **80+**

---

## 📊 New Features Summary Table

| # | Category | Feature | Impact |
|---|----------|---------|--------|
| 1 | 🔍 Search+ | Batch Search (List of 100 numbers ek saath) | 🔴 High |
| 2 | 🔍 Search+ | Reverse Search (Address/Father se → sabhi log) | 🔴 High |
| 3 | 🔍 Search+ | Fuzzy Address Matching (typo tolerant) | 🟡 Med |
| 4 | 🔍 Search+ | Cross-Field Smart Search (ek box sab kuch) | 🟡 Med |
| 5 | 🔍 Search+ | Search History + Saved Searches | 🟢 Low |
| 6 | 🔍 Search+ | Bookmark / Favorites | 🟢 Low |
| 7 | 🕸️ Graph+ | Community Detection (Louvain Algorithm) | 🔴 High |
| 8 | 🕸️ Graph+ | Temporal Graph (Time-based relationship changes) | 🔴 High |
| 9 | 🕸️ Graph+ | Graph Comparison (2 networks overlay) | 🟡 Med |
| 10 | 🕸️ Graph+ | Cluster Auto-Detection + Naming | 🟡 Med |
| 11 | 🕸️ Graph+ | Ego Network (1 person ke pure connections ka isolated view) | 🟡 Med |
| 12 | 🕸️ Graph+ | Graph Screenshot + Share | 🟢 Low |
| 13 | 🤖 AI/ML | Predictive Link Analysis (missing links predict karo) | 🔴 High |
| 14 | 🤖 AI/ML | Anomaly Detection (unusual patterns auto-flag) | 🔴 High |
| 15 | 🤖 AI/ML | Face Recognition (offline photo match) | 🟡 Med |
| 16 | 🤖 AI/ML | NER — Name Entity Recognition (free text se extract) | 🟡 Med |
| 17 | 🤖 AI/ML | Duplicate Probability Score (ML-based) | 🟡 Med |
| 18 | 🤖 AI/ML | Auto-Categorize Records (Student/Business/Govt) | 🟢 Low |
| 19 | 📞 Comms | CDR Analysis (Call Detail Records pattern) | 🔴 High |
| 20 | 📞 Comms | SIM Swap Detection Timeline | 🔴 High |
| 21 | 📞 Comms | Tower/Cell Location Mapping | 🟡 Med |
| 22 | 📞 Comms | IMEI Tracking (device change detection) | 🟡 Med |
| 23 | 📞 Comms | Telecom Circle Migration Pattern | 🟡 Med |
| 24 | 💰 Financial | UPI Transaction Flow Graph | 🔴 High |
| 25 | 💰 Financial | Money Mule Detection | 🔴 High |
| 26 | 💰 Financial | Benami Network Finder | 🟡 Med |
| 27 | 💰 Financial | Multi-Bank Account Link Mapper | 🟡 Med |
| 28 | 💰 Financial | GST/PAN Cross-Reference | 🟡 Med |
| 29 | 🌐 Digital | Username Correlation (same username cross-platform) | 🔴 High |
| 30 | 🌐 Digital | Email Breach Database (offline hash lookup) | 🟡 Med |
| 31 | 🌐 Digital | Device Fingerprint Tracker | 🟡 Med |
| 32 | 🌐 Digital | Dark Web Mention Scanner (offline dump) | 🟡 Med |
| 33 | 🌐 Digital | Social Media Activity Timeline | 🟢 Low |
| 34 | 👥 Team | Multi-User Encrypted Sync (P2P via WiFi Direct) | 🔴 High |
| 35 | 👥 Team | Role-Based Access (Admin/Analyst/Viewer) | 🟡 Med |
| 36 | 👥 Team | Shared Case Boards (real-time collaboration) | 🟡 Med |
| 37 | 👥 Team | Activity Log (kaun kya search kar raha hai) | 🟡 Med |
| 38 | 👥 Team | Task Assignment on Case Board | 🟢 Low |
| 39 | 🎯 Field Ops | Geofence Alert (area mein koi enter kare to alert) | 🔴 High |
| 40 | 🎯 Field Ops | Proximity Alert (2 suspects same area mein) | 🔴 High |
| 41 | 🎯 Field Ops | Field Report Template (quick notes) | 🟡 Med |
| 42 | 🎯 Field Ops | Voice-to-Text Field Notes | 🟡 Med |
| 43 | 🎯 Field Ops | Live GPS Pin Drop + Attach to Record | 🟢 Low |
| 44 | 📊 Reports | Intelligence Dashboard (stats + charts) | 🔴 High |
| 45 | 📊 Reports | Auto-Generated Intel Report | 🟡 Med |
| 46 | 📊 Reports | Timeline Visualization (person's life events) | 🟡 Med |
| 47 | 📊 Reports | Network Statistics (density, diameter, clusters) | 🟡 Med |
| 48 | 📊 Reports | Comparative Analysis Report (2 persons side-by-side) | 🟢 Low |
| 49 | 🔐 Security+ | Self-Destruct Timer (auto-wipe after X days) | 🟡 Med |
| 50 | 🔐 Security+ | Tamper Detection (screenshot/screen record block) | 🟡 Med |
| 51 | 🔐 Security+ | Steganography Mode (app icon as calculator) | 🟡 Med |
| 52 | 🔐 Security+ | Dead Man's Switch (no login for 7 days → auto-wipe) | 🟢 Low |
| 53 | 🔐 Security+ | Encrypted QR Share (record share via QR code) | 🟢 Low |
| 54 | 🌐 Hybrid | PINCODE → District/State/Coordinates via India Post API (opt-in, cached, labelled) | 🟡 Med |

---

## 🔍 Category 1: Advanced Search Features

### 1. Batch Search (Bulk Number Lookup)
```
Use Case: Aapke paas ek list hai 100 suspect numbers ki

Input: Paste ya file upload karo
  9876543210
  9123456789
  9555555555
  ... (100 numbers)

Output: Table format mein sabke results
  ┌────────────┬──────────────┬────────────┬────────┐
  │ Mobile     │ Name         │ Address    │ Status │
  ├────────────┼──────────────┼────────────┼────────┤
  │ 9876543210 │ Rajesh Kumar │ Delhi      │ ✅ Found│
  │ 9123456789 │ -            │ -          │ ❌ None │
  │ 9555555555 │ Amit Singh   │ Lucknow    │ ✅ Found│
  └────────────┴──────────────┴────────────┴────────┘

Fayda: 100 numbers manually search karne mein 30 min
       Batch search mein → 2 seconds
```

### 2. Reverse Search
```
Normal Search: Mobile → Person details
Reverse Search: Address/Father/Email → ALL persons linked

Example:
  Reverse search: "Block-52, Aali Village, Delhi-110019"
  Result: 7 persons found at this address
    → Rajesh Kumar (9876543210)
    → Priya Kumar (9876543211)
    → Amit Kumar (9876543212)
    → ... 4 more

Use Case: Ek address par kitne log registered hain? Safe house detection.
```

### 3. Fuzzy Address Matching
```
Problem: Address kabhi exact nahi hota
  Record 1: "B-52, Aali Vihar, New Delhi"
  Record 2: "Block 52, Ali Village, Delhi"
  Record 3: "B/52 Aali, South Delhi-19"

Solution: Fuzzy matching (Jaccard + Token Sort Ratio)
  → Yeh teeno SAME address hain (similarity: 82%)
  → Automatically group kar do
```

### 4. Cross-Field Smart Search
```
Ek hi search box mein kuch bhi daalo:
  "Rajesh 110019 Jio"

Engine automatically detect karega:
  → "Rajesh" = Name field
  → "110019" = Pincode field
  → "Jio" = Operator field

Result: Name=Rajesh AND Pincode=110019 AND Operator=Jio
```

### 5. Search History + Saved Searches
```
Recent Searches:
  🕐 2 min ago  →  "9876543210"
  🕐 15 min ago →  "Rajesh Kumar Delhi"
  🕐 1 hr ago   →  "Batch: 50 numbers"

Saved Searches:
  ⭐ "All Jio Delhi numbers with 2+ alts"
  ⭐ "Pincode 226001 family clusters"
```

---

## 🕸️ Category 2: Advanced Graph Intelligence

### 7. Community Detection (Louvain Algorithm)
```
Problem: 500 nodes ka graph hai, kaun kis group mein hai?

Louvain Algorithm automatically detect karega:
  🔵 Community A (23 nodes) — "Delhi South Family Network"
  🟢 Community B (15 nodes) — "Lucknow Business Circle"
  🔴 Community C (8 nodes)  — "Cross-state SIM Network" ⚠️
  🟡 Community D (4 nodes)  — "Isolated Cluster"

Visual: Har community alag color mein, grouped together
Bridge nodes (jo 2 communities jodein) = HIGHLIGHTED
```

### 8. Temporal Graph (Time-Based)
```
Slider: [2018]────────[2021]────────[2024]

2018: Rajesh ←→ 3 connections (Delhi only)
2020: Rajesh ←→ 7 connections (Delhi + UP)
2022: Rajesh ←→ 15 connections (multi-state)
2024: Rajesh ←→ 22 connections (PAN India)

Insight: Network 2020 mein suddenly 2x grow hua
         → Kya hua 2020 mein? New business? New SIMs?

Playback: ▶️ Animation dikhaye graph kaise grow hua over time
```

### 9. Graph Comparison
```
Case 1: Suspect A ka network (45 nodes)
Case 2: Suspect B ka network (38 nodes)

Overlay mode:
  → 6 COMMON NODES found!
  → Node "9111111111" appears in BOTH networks
  → Address "MG Road, Lucknow" common in both
  → Father name "Mohammad Ismail" shared

Verdict: Suspect A aur B connected hain through 6 common points
```

### 11. Ego Network (Person-Centric View)
```
Traditional Graph: Sabke connections ek saath (messy)

Ego Network: Sirf 1 person ke connections, clean concentric circles

         Level 3 (weak ties)
       ╱                    ╲
    Level 2 (indirect)
     ╱                  ╲
  Level 1 (direct)
   ╱              ╲
  ●  TARGET  ●
   ╲              ╱
  Level 1
     ╲                  ╱
    Level 2
       ╲                    ╱
         Level 3

Stats sidebar:
  Direct contacts: 12
  2-hop reach: 89
  3-hop reach: 456
  Strongest link: Amit K. (4 shared fields)
```

---

## 🤖 Category 3: AI/ML Intelligence

### 13. Predictive Link Analysis
```
Algorithm: Graph Neural Network (offline, on-device)

Input: Existing graph connections
Output: "Missing links" jo probably exist karti hain

Prediction:
  ⚡ "Rajesh Kumar" aur "Suresh Sharma" ke beech
     KOI direct link nahi hai, LEKIN:
     → Dono ka alt_mobile same circle hai
     → Dono ke father ka naam similar hai
     → Dono ke address ka pincode adjacent hai
     
  🔮 Predicted Link Probability: 78%
  Suggestion: "Yeh dono connected ho sakte hain — verify karein"
```

### 14. Anomaly Detection (Auto-Flag)
```
System automatically flag karega:

⚠️ ANOMALY TYPE 1 — "Number Hoarding"
   Person: Ravi Gupta
   Issue: 23 different mobile numbers registered
   Normal: 1-3 numbers
   Severity: HIGH

⚠️ ANOMALY TYPE 2 — "Address Impossible"
   Person: Amit Shah
   Issue: 2 active SIMs with address 800km apart
   Record 1: Delhi | Record 2: Chennai | Same date
   Severity: MEDIUM

⚠️ ANOMALY TYPE 3 — "Identity Rotation"
   Mobile: 9876543210
   Issue: Name changed 4 times in records
   Krishan → Krishna → K. Kumar → Kishan K.
   Severity: HIGH

⚠️ ANOMALY TYPE 4 — "Hub Address"
   Address: "B-52, Sector 18, Noida"
   Issue: 47 different people registered here
   Normal for residential: 2-6 people
   Possible: Fake address / Commercial misuse
```

### 15. Face Recognition (Offline)
```
Use Case: Photo se person identify karo

1. Camera se photo lo ya gallery se select karo
2. ML Kit Face Detection → face extract
3. Face embedding generate karo (MobileFaceNet — offline, 5 MB model)
4. Compare against stored face embeddings in database

Result:
  📸 Face matched with 92% confidence
  → Rajesh Kumar (Record #456789)
  → Mobile: 9876543210

Bonus: Ek case board mein photo attach karo, 
       system auto-link kar dega agar face match ho
```

> **Flutter client status:** `FaceRecognitionScreen` runs ML Kit Face Detection fully offline (bounding boxes, smile/eye/yaw attributes, cropped faces + SHA-256 manifest), without identity matching or match percentages. See [Face detection (no identity matching)](#face-detection-no-identity-matching) below.

### 16. NER — Named Entity Recognition
```
Use Case: Koi raw text / paragraph paste karo, system auto-extract kare

Input Text:
  "Kal Rajesh Kumar ka phone aaya tha number 9876543210 se.
   Woh Sector 18 Noida mein rehta hai. Uska Aadhaar number
   1234-5678-9012 hai aur PAN ABCDE1234F hai."

Auto-Extracted:
  👤 Name: Rajesh Kumar
  📱 Mobile: 9876543210
  📍 Address: Sector 18, Noida
  🆔 Aadhaar: 1234-5678-9012
  🆔 PAN: ABCDE1234F

Action: [Search All] [Add to Case] [Create Record]
```

---

## 📞 Category 4: Communication Intelligence

### 19. CDR Analysis (Call Detail Records)
```
Agar aapke paas kisi person ka CDR CSV milta hai:

Import karke analysis:
  📊 Top 10 most called numbers
  📊 Call frequency heatmap (kis din, kis time)
  📊 Unusual call patterns (raat 2 baje daily calls)
  📊 Common contacts between 2 CDRs
  🕸️ CDR Network Graph (kaun kisko call karta hai)

Timeline:
  ██████░░░░ Morning (6-12): 60% calls
  ░░██░░░░░░ Afternoon (12-6): 20% calls
  ░░░░░░░███ Night (10-2): 20% calls ⚠️ Unusual
```

> **Flutter client status:** `CdrAnalysisScreen` parses user-selected CSV files on-device (`lib/data/offline/cdr_csv_importer.dart`) and stages verified parses as encrypted local drafts (`Stage encrypted`), since no CDR import FFI is exposed in the Rust engine yet. See [CDR / tower CSV import](#cdr--tower-csv-import) below.

### 20. SIM Swap Detection
```
Timeline analysis:
  📱 9876543210
    Jan 2022: Owner = "Rajesh Kumar" | Operator = Jio
    Mar 2022: ⚠️ Owner changed → "Raju K." (same number!)
    Jun 2022: ⚠️ Operator changed → Airtel (number ported)
    Sep 2022: ⚠️ Address changed → Mumbai (was Delhi)

Alert: "SIM SWAP suspected — 3 identity changes in 8 months"
```

### 22. IMEI Device Tracking
```
Agar IMEI data available hai:

IMEI: 35267080XXXXXXX
  → Device: Samsung Galaxy A14
  → Linked numbers over time:
    2022: 9876543210 (Rajesh Kumar)
    2023: 9123456789 (Amit Singh) ← Different person, same phone!
    2024: 9555555555 (Unknown)

Insight: Yeh phone 3 logon ne use kiya
         → Stolen device? Shared device? Investigation needed
```

---

## 💰 Category 5: Financial Intelligence

### 24. UPI Transaction Flow Graph
```
Agar UPI data available hai:

Money Flow Graph:
  Rajesh (9876@ybl)
    ├──₹50,000──→ Amit (amit@okaxis)
    │                 ├──₹25,000──→ Unknown (xyz@paytm)
    │                 └──₹20,000──→ Suresh (suresh@ybl)
    ├──₹30,000──→ Suresh (suresh@ybl)  ← CIRCULAR! ⚠️
    └──₹10,000──→ Priya (priya@upi)

Alerts:
  🚨 Circular transaction detected: Rajesh → Amit → Suresh → Rajesh
  🚨 Cash funnel: Multiple small amounts converging to 1 account
```

### 25. Money Mule Detection
```
Pattern Detection:
  
  Type 1 — "Funnel Account"
    50 different accounts ──→ 1 account ──→ 1 withdrawal
    ⚠️ Alert: Account X received money from 50 sources in 7 days

  Type 2 — "Layering"  
    A → B → C → D → E (same amount, 5 hops in 24 hours)
    ⚠️ Alert: ₹5,00,000 passed through 5 accounts in 1 day

  Type 3 — "Smurfing"
    A → B: ₹9,900 (just under ₹10,000 reporting limit)
    A → C: ₹9,800
    A → D: ₹9,950
    ⚠️ Alert: 15 transactions just below reporting threshold
```

### 26. Benami Network Finder
```
Problem: Property/accounts kisi aur ke naam par

Detection:
  Rajesh Kumar (Age 25, Student)
    → 3 Bank accounts (total balance: ₹85 Lakh)
    → 2 Vehicles (BMW, Fortuner)
    → GST registration (₹2 Cr turnover)
    → Father: Daily wage worker

  ⚠️ BENAMI ALERT: Income-Asset mismatch
  Score: 94% probability of benami arrangement
  
  Linked actual owner (predicted):
    → Suresh Agarwal (same address, 2-hop connection)
    → Has 12 other similar "front" profiles
```

---

## 🌐 Category 6: Digital Footprint

### 29. Username Correlation
```
Input: Instagram handle = "@rajesh_k85"

Cross-platform search:
  Instagram:  @rajesh_k85 ✅ Found
  Twitter/X:  @rajesh_k85 ✅ Found (same username!)
  Telegram:   @rajesh_k85 ✅ Found
  GitHub:     rajesh_k85  ✅ Found
  LinkedIn:   rajesh-k85  ✅ Possible match

Database correlation:
  → "rajesh_k85" pattern matches 3 records
  → Email "rajesh.k85@gmail.com" found in Record #789
  → Likely same person across all platforms
```

### 30. Email Breach Database
```
Offline breach hash database (~5 GB compressed):
  Contains: SHA-256 hashes of breached emails

Search: "rajesh@gmail.com"
  → Hash match found in 3 breaches:
    2019: LinkedIn breach (email + password hash)
    2020: BigBasket breach (email + phone + address)
    2021: MobiKwik breach (email + Aadhaar + PAN)

  ⚠️ This person's data is widely compromised
  → Cross-reference breach data with database records
```

### 31. Device Fingerprint Tracker
```
From available data, track device changes:

Person: Rajesh Kumar
  2020: OnePlus 7T (Android 10) — IP: Delhi range
  2021: Samsung A52 (Android 11) — IP: Lucknow range
  2022: iPhone 13 (iOS 16) — IP: Mumbai range ← Big upgrade
  2023: iPhone 13 (iOS 17) — IP: Dubai range ← International!

Insight: Income level suddenly jumped in 2022
         Moved internationally in 2023
```

---

## 👥 Category 7: Team Collaboration

### 34. Multi-User Encrypted P2P Sync
```
Scenario: 3 field agents, same investigation, no internet

Phone A ←──WiFi Direct──→ Phone B
              │
              └──WiFi Direct──→ Phone C

Sync features:
  → Case boards sync automatically
  → Watchlist shared across all phones
  → Search logs aggregated
  → New records/edits merged via CRDT
  → All traffic AES-256 encrypted
```

### 37. Activity Log (Audit Trail)
```
WHO searched WHAT and WHEN:

Activity Feed:
  🔍 Agent Alpha searched "9876543210" — 14:23
  📌 Agent Alpha pinned "Rajesh K." to Case #7 — 14:25
  🔍 Agent Beta searched "Block 52 Aali" — 14:30
  ✏️ Agent Beta edited Record #456 (added note) — 14:32
  🚨 COLLISION: Agent Alpha's search hit Agent Beta's watchlist — 14:35

Use Case: Accountability + coordination between team members
```

---

## 🎯 Category 8: Field Operations

### 39. Geofence Alert
```
Setup:
  Draw circle on map: Center = 28.5355, 77.3910 (Noida Sec 18)
  Radius: 2 km
  Linked records: All records with pincode 201301-201310

Alert triggers when:
  → New record found in this geofence
  → Any watchlisted person's address falls in geofence
  → Two suspects' addresses both in same geofence

Notification:
  🚨 "Suspect Amit's new address is within 1.2 km of Geofence #3"
```

### 40. Proximity Alert
```
Setup:
  Monitor: Suspect A (Delhi addresses)
           Suspect B (Lucknow addresses)

Alert triggers when:
  → Both suspects have records in same pincode
  → Both suspects' alt numbers have same telecom circle
  → Both appear at common 3rd party's address

Notification:
  🚨 "Suspect A and Suspect B both have connections in
      Pincode 226001 (Lucknow) — possible meeting point"
```

### 42. Voice-to-Text Field Notes
```
Field agent is in the field, can't type:

🎤 [Record] "Suspect ka ghar Block 52 mein hai, 
              blue gate, do manzila, baaju mein 
              Sharma General Store hai, number plate 
              UP42 AB 1234 dikha"

Auto-extracted:
  📍 Location: Block 52
  🏠 Description: Blue gate, 2-floor building
  🏪 Landmark: Sharma General Store
  🚗 Vehicle: UP42 AB 1234

Action: [Attach to Record] [Search Vehicle] [Pin on Map]
```

> **Flutter client status:** `VoiceToTextScreen` uses `speech_to_text` (`SpeechListenOptions(onDevice: true)`) and saves kept transcripts to the encrypted-draft store as `voice_note`. See [Voice notes](#voice-notes) below.

---

## 📊 Category 9: Intelligence Dashboard & Reports

### 44. Intelligence Dashboard
```
┌────────────────────────────────────────┐
│ 📊 FBI INTELLIGENCE DASHBOARD          │
├────────────────────────────────────────┤
│                                        │
│  Total Records: 1,78,00,00,000         │
│  Searches Today: 247                   │
│  Active Cases: 12                      │
│  Watchlist Hits: 3 🚨                  │
│                                        │
│  ┌──────────────┐ ┌──────────────┐     │
│  │ Top States   │ │ Top Operators│     │
│  │ 1. UP: 34%   │ │ 1. Jio: 42% │     │
│  │ 2. MH: 18%   │ │ 2. Airtel:28│     │
│  │ 3. DL: 12%   │ │ 3. Vi: 15%  │     │
│  └──────────────┘ └──────────────┘     │
│                                        │
│  ┌──────────────────────────────┐      │
│  │ Anomalies Detected Today     │      │
│  │ 🔴 5 Number Hoarders         │      │
│  │ 🟡 12 Address Impossibles    │      │
│  │ 🟢 3 Identity Rotations      │      │
│  └──────────────────────────────┘      │
│                                        │
│  Recent Activity Heatmap (by hour):    │
│  ▁▂▃▅▇█▇▅▃▂▁▁▁▂▃▅▇█▇▅▃▂▁▁            │
│  0  3  6  9  12 15 18 21  0            │
└────────────────────────────────────────┘
```

### 46. Timeline Visualization
```
Person: Rajesh Kumar — LIFE TIMELINE

2015 ─── First SIM registered (Jio, Delhi)
  │
2017 ─── Second SIM (Airtel, Delhi)
  │      Father's address: Saket
  │
2019 ─── Alt mobile number added
  │      Email registered: rajesh@gmail.com
  │      Instagram: @rajesh_k85
  │
2020 ─── Address changed → Lucknow ← ⚠️ MIGRATION
  │      New SIM (UP East circle)
  │      UPI ID: 9876@ybl
  │
2022 ─── Vehicle registered: UP42 AB 1234
  │      GST registration (business started?)
  │      3rd SIM added
  │
2024 ─── PAN linked to new bank account
         Address changed → Mumbai ← ⚠️ MIGRATION

Insight: 3 migrations in 5 years, sudden business activity in 2022
```

### 48. Comparative Analysis
```
┌──────────────────┬──────────────────┐
│   SUSPECT A      │   SUSPECT B      │
├──────────────────┼──────────────────┤
│ Rajesh Kumar     │ Suresh Sharma    │
│ Age: ~30         │ Age: ~35         │
│ Delhi → Lucknow  │ Delhi → Lucknow  │ ← SAME MIGRATION!
│ Jio (UP East)    │ Jio (UP East)    │ ← SAME CIRCLE!
│ 3 SIMs           │ 5 SIMs           │
│ Father: Ram K.   │ Father: Hari S.  │
│                  │                  │
│ COMMON LINKS:    │                  │
│ ✅ Same pincode (226001)            │
│ ✅ Same alt number (9111111111)     │
│ ✅ Same telecom circle              │
│ ✅ Migrated same year (2020)        │
│                  │                  │
│ Connection Score: 87% LINKED        │
└──────────────────┴──────────────────┘
```

---

## 🔐 Category 10: Advanced Security

### 49. Self-Destruct Timer
```
Setting: "Auto-wipe after 30 days of no login"

Day 1-29: Normal operation
Day 30: ⚠️ Warning notification (if possible)
Day 31: Auto-wipe sequence:
  1. Delete local_edits.db
  2. Delete cases.db
  3. Delete watchlist.db
  4. Delete search history
  5. Overwrite with random data (3 passes)
  6. App resets to fresh install state

Use Case: Agar phone confiscate ho jaye aur PIN na dein
```

### 50. Tamper Detection
```
Security measures:
  ❌ Screenshot blocked (FLAG_SECURE)
  ❌ Screen recording blocked
  ❌ App not visible in Recent Apps (blank preview)
  ❌ ADB debugging blocked when app is open
  ❌ USB data transfer blocked when app is open
  
  🚨 Root/Magisk detected → Show warning
  🚨 Xposed/Frida detected → Refuse to open database
  🚨 Debugger attached → Auto-lock + RAM wipe
```

### 51. Steganography Mode (Hidden App)
```
App icon options:
  Normal: 🔍 "FBI" app icon
  Hidden: 🔢 "Calculator" app icon + working calculator
  
Flow:
  1. User opens "Calculator" app
  2. Types secret code: "8523=" 
  3. Calculator transforms into FBI app
  4. Biometric prompt appears
  5. Full app access granted

From outside: Kisi ko pata nahi chalega ki yeh FBI app hai
```

### 53. Encrypted QR Share
```
Use Case: Ek agent doosre agent ko securely record share kare

Agent A:
  → Select record → "Share via QR"
  → Record data AES-256 encrypted → QR code generate

Agent B:
  → Open app → "Scan QR"
  → Decrypt with shared key
  → Record imported to local database

Fayda: No internet needed, no file transfer, no trace
```

> **Flutter client status:** `qr_share_screen.dart` / `qr_scan_screen.dart` use a SHA-256 checksum envelope (`lib/data/offline/qr_payload.dart`) for integrity verification (not encryption) and require confirmation + an active engine to write imports. See [QR import / share](#qr-import--share) below.

---

## 🌐 Hybrid Addition: 54. PINCODE → Geography Lookup

```
Offline first: SQLite shards remain the only source for records/search/graph.
Opt-in online: Settings → "Allow online pincode lookup"

Request:  GET https://api.postalpincode.in/pincode/110001
Response: [{"Status":"Success","Message":"...","PostOffice":[
             {"District":"New Delhi","State":"Delhi","Latitude":"28.6315",
              "Longitude":"77.2167", ...}]}]

UI wiring (already implemented in fbi_v2):
  • Profile → Edit record → pincode field → [Lookup]
      fills state + village_city, never auto-saves to the shard
  • Map → if the record has no GPS coordinates, uses the pincode centroid
      and shows "Approximate pincode centroid from <source>"
  • Cache: pincode_cache table (7-day TTL, stale rows are labelled)
  • Source badges: postal_api | pincode_cache | stale_cache

Truth rule: a lookup result is geography enrichment, NOT real intelligence.
Online mode is OFF by default and never replaces offline shard data.
```

> **Flutter client details:** Configured via **Settings → Allow online pincode lookup** (`shared_preferences`), implemented in `lib/data/online/pincode_service.dart` (8s timeout), with `INTERNET` permission in `AndroidManifest.xml`, `http: ^1.2.2` in `pubspec.yaml`, and unit tests in `test/pincode_service_test.dart`. See [Hybrid mode (offline core + opt-in online enrichment)](#hybrid-mode-offline-core--opt-in-online-enrichment) below.

---

## 🎯 Recommended Implementation Priority

### v1.0 (Must Have — Pehle Banao)
1. Batch Search
2. Reverse Search
3. Community Detection
4. Anomaly Detection
5. Intelligence Dashboard
6. Tamper Detection

### v1.5 (Should Have — Jaldi Banao)
7. Temporal Graph
8. CDR Analysis
9. SIM Swap Detection
10. Username Correlation
11. Timeline Visualization
12. Voice-to-Text Field Notes

### v2.0 (Nice to Have — Baad Mein)
13. Face Recognition
14. UPI Transaction Flow
15. Multi-User P2P Sync
16. Geofence Alert
17. Steganography Mode
18. Self-Destruct Timer

---

# 📋 Existing Features (Merged from FEATURES.md)

## Feature Matrix

| Category | Feature | Priority | Phase |
|----------|---------|----------|-------|
| 🔍 Search | FTS5 Search (all shards parallel) | 🔴 Critical | Phase 2 |
| 🔍 Search | Phonetic Search (Soundex/Metaphone Hindi) | 🟡 High | Phase 6 |
| 🔍 Search | Regex & Wildcard Pattern (`98??59??91`) | 🟡 High | Phase 2 |
| 🔍 Search | Multi-Filter Builder (Pincode, State, Operator) | 🟡 High | Phase 2 |
| 👤 Profile | Full Record View (Master Profile Card) | 🔴 Critical | Phase 2 |
| 👤 Profile | Record Edit + Save (ZSTD re-compress) | 🔴 Critical | Phase 5 |
| 👤 Profile | Version History / Audit Log | 🟢 Medium | Phase 5 |
| 🕸️ Graph | Multi-Hop BFS (3 levels deep) | 🔴 Critical | Phase 3 |
| 🕸️ Graph | Force-Directed Interactive Canvas | 🔴 Critical | Phase 3 |
| 🕸️ Graph | Tap-to-Expand (Infinite Hop) | 🟡 High | Phase 3 |
| 🕸️ Graph | Shortest Path Finder (A → B) | 🟡 High | Phase 3 |
| 🧠 Intel | Kingpin Detection (Betweenness Centrality) | 🟡 High | Phase 3 |
| 🧠 Intel | Ghost/Burner Node Alert (6+ SIMs) | 🟡 High | Phase 3 |
| 🧠 Intel | Identity Morphing Score (0-100%) | 🟢 Medium | Phase 4 |
| 🧠 Intel | Migration/Movement Trail on Map | 🟢 Medium | Phase 6 |
| 🕵️ Case | Watchlist + Collision Alert (Tripwire) | 🟡 High | Phase 4 |
| 🕵️ Case | Common Denominator Finder | 🟡 High | Phase 4 |
| 🕵️ Case | Case Board (Pin, Link, Annotate) | 🟢 Medium | Phase 4 |
| 🕵️ Case | Hypothesis Sandbox (What-If links) | 🟢 Medium | Phase 4 |
| 🗺️ Map | Offline Pincode Geo-Mapper | 🟢 Medium | Phase 6 |
| 🗺️ Map | Cluster Heatmap | 🟢 Medium | Phase 6 |
| 🔐 Security | AES-256 / SQLCipher Encryption | 🔴 Critical | Phase 5 |
| 🔐 Security | Biometric (Fingerprint) Unlock | 🟡 High | Phase 5 |
| 🔐 Security | Duress / Decoy PIN | 🟡 High | Phase 5 |
| 🔐 Security | Zero-Trace RAM Wipe | 🟡 High | Phase 5 |
| 🔐 Security | Delta Sync Layer (local_edits.db) | 🔴 Critical | Phase 5 |
| 📥 Import | Bulk CSV / Excel / VCF Importer | 🟢 Medium | Phase 6 |
| 📷 OCR | Offline Camera-to-Search (ML Kit) | 🟢 Medium | Phase 6 |
| 📤 Export | One-Tap Dossier PDF Export | 🟢 Medium | Phase 6 |

---

## Feature Details

### 🔍 1. Smart Search System

#### FTS5 Trigram Search
- shards mein simultaneously search via Rust engine
- **Response time**: <15ms for exact, <50ms for fuzzy
- Results sorted by relevance score
- Pagination support (load more on scroll)

#### Phonetic Search (Hindi Names)
```
Input: "Prashant"
Matches: Prashant, Prasant, Prashant, Parshant
Algorithm: Double Metaphone + Hindi Soundex variant
```

#### Regex & Wildcard
```
Pattern: 98??59??91
Matches: 9876594891, 9800590091, etc.
Use case: Partial number recovery from damaged documents
```

#### Multi-Filter Builder
```
Search: "Rajesh"
+ Filter: State = "Delhi"
+ Filter: Operator = "Jio"
+ Filter: Pincode = 110001-110099
Result: Narrowed from 50,000 → 234 records
```

---

### 🕸️ 2. Relationship Graph Engine

#### Multi-Hop BFS Resolution
```
Hop 0: Target Record
  └── mobile: 9999999891
  └── alt_mobile: 9999599891
  └── father: Dharamveer
  └── address: Block-52, Aali, Delhi-110019

Hop 1: Direct Links (search each field)
  ├── 9999599891 → Record B (alt number match)
  ├── Dharamveer + 110019 → Record C (same father+area)
  └── Block-52 Aali → Record D, E (same address)

Hop 2: Extended Network
  ├── Record B's alt_mobile → Record F
  ├── Record C's email → Record G
  └── Record D's father → Record H

Hop 3: Deep Network (hidden connections)
  └── Record F ←→ Record H (shared contact discovered!)
```

#### Link Types
| Link Type | Detection Logic |
|-----------|----------------|
| `SHARED_PHONE` | Same mobile or alt_mobile |
| `SAME_FATHER` | Same father_name + nearby pincode |
| `SAME_ADDRESS` | Same house/street/pincode combo |
| `SHARED_EMAIL` | Same email address |
| `SHARED_ALT` | One's alt is another's primary |
| `FAMILY_CLUSTER` | Same father + same address |

#### Kingpin Detection
- **Betweenness Centrality**: Node jo sabse zyada shortest paths par baitha ho
- **Degree Centrality**: Node ke sabse zyada direct connections
- Red highlight = Top 3 central nodes in visible graph
- Auto-alert when centrality score > threshold

#### Ghost/Burner Node Alert
```
Alert triggers when:
- 1 address has 6+ different active mobiles
- 1 alt_number linked to 10+ different names
- 1 father_name + pincode has 8+ records with different names
```

---

### 🕵️ 3. Investigation Tools

#### Watchlist (Tripwire System)
```
Watchlist Entry: mobile=9876543210, tag="Suspect Alpha"

Later, user searches unrelated person "Ramesh"
  → Graph expands to Hop 2
  → Hop 2 node has alt_mobile = 9876543210
  → 🚨 COLLISION ALERT: "Ramesh is 2 hops from Suspect Alpha"
```

#### Common Denominator Finder
```
Input: 5 suspect mobiles
  [9876543210, 9123456789, 9555555555, 9888888888, 9444444444]

Output:
  ✅ Common Telecom Circle: "UP East"
  ✅ Common Pincode Range: 226001-226030 (Lucknow)
  ✅ Common Contact: 9111111111 appears in 4/5 records as alt_mobile
  ✅ Common Father Name Pattern: "Mohammad" (3/5 match)
```

#### Identity Morphing Score
```
Record A: Name="Krishan Kumar", Father="Dharamveer", Mobile=9999999891
Record B: Name="Krishna K.",    Father="Dharam Veer", Mobile=9999999891

Identity Morphing Score: 72%
  - Name similarity: 78% (Levenshtein + Phonetic)
  - Father similarity: 85%
  - Same mobile: 100%
  - Different address: -15%
  Verdict: "HIGH PROBABILITY - Same person, modified identity"
```

#### Case Board
- Drag-and-drop nodes from search results
- Draw custom arrows between nodes with labels
- Attach voice notes, photos, text annotations
- Color-code nodes by category (suspect, witness, victim)
- Save/load multiple case boards
- Export case board as image/PDF

---

### 🔐 4. Security Features

#### Encryption Stack
```
Layer 1: SSD/SD Card shards → SQLCipher (AES-256-CBC)
Layer 2: Internal databases → SQLCipher + Android Keystore
Layer 3: In-memory buffers → Zero-fill on dealloc
Layer 4: App access → Biometric + PIN
```

#### Duress/Decoy PIN
| PIN | Action |
|-----|--------|
| Real PIN (e.g., 1234) | Opens full shard database + all features |
| Decoy PIN (e.g., 5678) | Opens fake phonebook (500 dummy contacts) |
| Panic PIN (e.g., 0000) | Wipes local_edits.db + cases.db + watchlist.db |

#### Zero-Trace RAM Wipe
- Triggered on: screen lock, app switch, app close
- Actions:
  1. `memset(0)` all decompressed ZSTD buffers
  2. Clear FTS5 query cache
  3. Drop all SQLite WAL pages from memory
  4. Clear Kotlin ViewModel state
  5. Clear clipboard if app data was copied

---

### 🗺️ 5. Mapping & Visualization

#### Offline Pincode Geo-Mapper
- 19,000 Indian pincodes with GPS coordinates (~2 MB JSON)
- Offline map tiles via `osmdroid` (pre-downloaded India tiles)
- Pin markers for search results
- Cluster heatmap for high-density areas

#### Migration Trail
```
Record analysis across multiple entries:
  2019: Mobile circle = "Delhi" → Address = "Saket, Delhi"
  2021: Mobile circle = "UP East" → Address = "Lucknow"
  2023: Mobile circle = "Maharashtra" → Address = "Pune"

Map shows: Delhi ──→ Lucknow ──→ Pune (directional arrows)
```

---

### 📥 6. Data Import & Export

#### Bulk Importer
| Format | Support |
|--------|---------|
| CSV | ✅ Column mapping wizard |
| Excel (.xlsx) | ✅ Sheet selector |
| VCF (vCard) | ✅ Contact phonebook import |
| JSON | ✅ Direct key mapping |

#### OCR Camera Search
- Point camera at visiting card / document / board
- ML Kit offline text recognition extracts numbers & names
- Auto-search extracted text in database
- Works without internet

> **Flutter client status:** Implemented as **Search → Scan & Add** (`Route.ocrScan`, `lib/screens/capture/ocr_scan_screen.dart`) plus **Live scan** (`LiveOcrScreen`), multi-page PDF import (up to 20 pages), `DuplicateGuard`, encrypted draft storage, and real shard saves. See [Camera OCR — Scan & Add](#camera-ocr--scan--add) below.

#### Dossier Export
- One-tap PDF generation for any profile
- Includes: full record details + relationship graph image + connection list
- Encrypted PDF option with password protection

> **Flutter client status:** **Export PDF** (`lib/data/offline/dossier_pdf.dart`, `pdf` + `printing`) builds real PDFs omitting empty columns and logs to `export_audit`, alongside local **Photo attachments** (`lib/data/offline/attachment_store.dart`). See [Dossier PDF and photo attachments](#dossier-pdf-and-photo-attachments) below.

---

# 📱 Flutter Client Features & Implementation (Merged from README_FLUTTER.md)

Flutter/Dart port of the original Kotlin/Jetpack Compose client. The Rust
intelligence engine stays native and is called through `dart:ffi`.

## Truth rules

- Search, dossier and graph screens are backed by the **real** SQLite shards.
- A missing library, shard or record produces an explicit error — never a
  fabricated value. See `lib/data/offline/rust_bridge*.dart` and `lib/data/offline/fbi_repository.dart`.
- Every screen that is not backed by real data is marked with the
  `DemoDataBanner` by the app root. Scan, live OCR, QR import/share, encrypted
  drafts, CDR import, face detection and voice notes are real on-device
  features; they never fabricate shard writes.

## Layout

```
lib/
  main.dart                 startup: local DB seed, engine init, status line
  app.dart                  navigation (Screen + Route) and module hubs
  models/                   record, family and governance models
  data/                     FFI bridge, repositories, validators
  theme/                    tactical design system, icons, demo banner
  screens/                  all domain screens (generic CRUD for 77 governance/body tables)
assets/svg/                 1000 offline SVG icons
rust-core/                  native engine (+ C-ABI exports in src/ffi.rs)
test/                       unit tests for validators and seed models
```

## Native engine

The Kotlin app used JNI symbols (`Java_com_fbi_ui_bridge_RustBridge_*`). Those
are still present, but Flutter cannot call them. `rust-core/src/ffi.rs` adds a
plain C ABI (`fbi_init_engine`, `fbi_search_records`, `fbi_get_record`,
`fbi_save_record`, `fbi_get_graph`, `fbi_detect_communities`,
`fbi_get_ego_network`, `fbi_free_string`, …).

Rebuild and place the library where `flutter run` packages it:

```bash
cd rust-core
cargo build --release
# Android: copy target/<triple>/release/libdb_core.so into
# android/app/src/main/jniLibs/<abi>/
# Linux desktop: put libdb_core.so next to the executable
```

`lib/data/offline/rust_bridge_ffi.dart` loads `libdb_core.so` (Android/Linux),
`db_core.dll` (Windows) or `libdb_core.dylib` (macOS); on iOS it resolves the
symbols from the main process.

## Shard configuration

The shard directory is explicit configuration, never guessed. Create
`<app support dir>/fbi_config.json`:

```json
{ "ssd_path": "/storage/emulated/0/Android/data/com.fbi.intel/files/shards" }
```

Without it the status line reads
`DATA UNAVAILABLE — set ssd_path in filesDir/fbi_config.json` and the engine
stays closed. `FbiRepository.configure(path)` is the only way to open it.

## Hybrid mode (offline core + opt-in online enrichment)

The Rust engine and the shards stay **offline and authoritative**. Online
access is a separate, disabled-by-default layer used only to enrich geography:

- **Settings → Allow online pincode lookup** (persisted via `shared_preferences`)
- `lib/data/online/pincode_service.dart` calls
  `https://api.postalpincode.in/pincode/{pincode}` with an 8s timeout.
- Results are cached in `pincode_cache` (created by `LocalDatabase`), labelled
  with `source` (`postal_api` / `pincode_cache` / `stale_cache`), and never
  written to a shard automatically.
- Profile edit form has a **Lookup** button next to `pincode`: it fills
  `state` and `village_city`, but the user still presses **Save to real shard**.
- Map screen uses an online pincode **centroid** only when the record has no
  stored coordinates, and shows an explicit "approximate" note.
- Android needs `INTERNET` permission (already added); online mode is OFF
  until the user enables it. If the network fails, cached/stale results are
  still usable with their source label. Truth rule is unchanged: no invented
  records, scores or locations.

`INTERNET` permission is present in `AndroidManifest.xml`, `http: ^1.2.2` is
in `pubspec.yaml`, and `test/pincode_service_test.dart` verifies response
parsing without any network.

## Camera OCR — Scan & Add

Search → **Scan & Add** (or `Route.ocrScan`) opens
`lib/screens/capture/ocr_scan_screen.dart`.

- Capture with the camera or pick from the gallery (`image_picker`).
- Text is read fully on-device by `flutter_ocr_native` (ML Kit on Android,
  Apple Vision on iOS). The photo never leaves the phone.
- Aadhaar/PAN/voter ID/DL/passport parsing comes from the plugin; generic
  printed pages fall back to label→value and regex extraction in
  `lib/data/offline/ocr_record_mapper.dart`.
- Extracted values land in an editable form mapped 1:1 to
  `indian_user_master`. Fields without a certain value (for example a
  year-only DOB) are left blank instead of guessed.
- **Save to real shard** is enabled only when the Rust engine is connected.
  The screen never writes an invented record; after saving, **Open** jumps to
  the real dossier. The six routing columns are written directly and the
  remaining fields go into the shard's ZSTD payload; `get_record` fills any
  NULL fixed column from that payload, so rebuild `libdb_core.so` after
  updating (see **Native engine** above).
- Before writing, `DuplicateGuard` searches the same shard for the scanned
  mobile/PAN/Aadhaar/email. A hit shows the existing uid(s) and offers **Open
  existing** or **Save anyway**; nothing is merged or dropped silently.
- A multi-page **PDF** can be imported (up to 20 pages). Each page is rendered
  and OCR'd on-device, and the pages are merged with first-non-empty-wins in
  `OcrRecordMapper.mergeInto`.
- **Live scan** opens `LiveOcrScreen` (`camera` + `flutter_ocr_native`). The
  operator can auto-capture every 2s or take a frame manually; the chosen
  frame is handed to this review screen through an in-memory `ScanHandoff`.
- **Save encrypted draft** stores the review form locally with AES-256-CBC +
  HMAC-SHA256 (`lib/data/offline/draft_store.dart`). Drafts can be reopened, written to
  a shard later, or deleted from **Settings → Encrypted local drafts**.

Platform notes:

- Android: `CAMERA`, `RECORD_AUDIO` and the `RecognitionService` query are
  declared in `AndroidManifest.xml`; `image_picker` uses the system camera
  intent and the OCR plugin bundles ML Kit.
- iOS: `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`,
  `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` are
  set in `ios/Runner/Info.plist`. The deployment target is **15.5** because
  Google ML Kit Face Detection 9.x requires it (`ios/Podfile` and Xcode
  project).
- Linux desktop: install Tesseract
  (`sudo apt install libtesseract-dev tesseract-ocr-eng libleptonica-dev`).

## QR import / share

- **QR import** (`lib/screens/capture/qr_scan_screen.dart`, `mobile_scanner`) reads a
  single QR, verifies the SHA-256 checksum in
  `lib/data/offline/qr_payload.dart` (`{"v":1,"t":"record","d":{...},"h":"..."}`), and
  previews only the verified fields. Import writes to the shard only after
  confirmation and only when the engine is ready.
- **QR share** (`lib/screens/capture/qr_share_screen.dart`, `qr_flutter`) builds the
  envelope from a real shard record. The checksum proves integrity; it is not
  encryption.

## Voice notes

`VoiceToTextScreen` uses `speech_to_text` with
`SpeechListenOptions(onDevice: true)`. If the platform has no on-device
recognizer, the error is shown instead of a transcript. A kept transcript is
written to the encrypted-draft store as `voice_note`.

## Face detection (no identity matching)

`FaceRecognitionScreen` runs ML Kit Face Detection fully offline. It shows the
real bounding boxes, smile/eye/yaw attributes, and cropped faces. ML Kit does
not return an identity embedding, so the screen never shows a match percentage
or a name. **Save crops** writes the crops plus a SHA-256 manifest under the
app support directory.

## CDR / tower CSV import

`CdrAnalysisScreen` parses a user-selected CSV on-device
(`lib/data/offline/cdr_csv_importer.dart`). Headers are mapped through known aliases;
a fallback to the first two columns is flagged in the UI. Rows are previewed
with real counts and durations. The Rust engine exposes no CDR import FFI in
this build, so **Stage encrypted** stores the verified parse as a local draft
instead of pretending it was written to a shard.

## Dossier PDF and photo attachments

- **Export PDF** in the dossier builds a real PDF from the engine response
  (`lib/data/offline/dossier_pdf.dart`, `pdf`) and shares it through `printing`. Empty
  columns are omitted, never invented; the export is recorded in the local
  `export_audit` table.
- **Photo attachments** copy a camera/gallery photo into the app support
  directory and store its SHA-256, MIME type and size in `record_attachments`
  (`lib/data/offline/attachment_store.dart`). Attachments never enter a shard table on
  their own.

## API keys (Settings → Manage API Keys)

`flutter_secure_storage` holds third-party credentials in Android Keystore /
iOS Keychain. `lib/data/online/provider_catalog.dart` lists which features need
a key and which are offline/free. Only the pincode provider is wired today;
all other entries are **UI-only key slots** — saving a key does not fire a
request. Telecom/bank/government feeds need legal agreements, not just a key.
See [api_key.md](../api_key.md) (root) and [docs/ONLINE_PROVIDERS.md](./ONLINE_PROVIDERS.md) for the full feature/key matrix
(note: the newer online expansion also wires additional zero-key public APIs and keyed clients listed in those docs).

## Build & verify

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The Android host id is `com.fbi.intel` (minSdk 29), matching the original app.
