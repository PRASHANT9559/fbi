# 🏗️ Architecture — FBI Intelligence App

## High-Level Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│                    📱 ANDROID APP (Kotlin + Compose)                 │
│                                                                      │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │              UI LAYER (Jetpack Compose Screens)               │   │
│  │                                                                │   │
│  │  🔐 LockScreen    🔍 SearchScreen   👤 ProfileScreen           │   │
│  │  🕸️ GraphScreen   🗺️ MapScreen      🕵️ CaseBoardScreen        │   │
│  │  📊 Dashboard     🤖 AI/ML Screen    📞 CDR Screen              │   │
│  │  💰 Financial     🌐 Digital         🎯 FieldOps Screen         │   │
│  │  👥 Team Screen   🔐 Security Screen  📋 Dossier/PDF            │   │
│  │  ⚙️ Settings                                              │   │
│  └──────────────────────┬───────────────────────────────────────┘   │
│                         │                                            │
│  ┌──────────────────────▼───────────────────────────────────────┐   │
│  │            VIEWMODEL LAYER (Kotlin Coroutines + Flow)          │   │
│  │                                                                │   │
│  │  SearchVM │ ProfileVM │ GraphVM │ CaseVM │ MapVM               │   │
│  │  DashboardVM │ AnomalyVM │ FinancialVM │ DigitalVM              │   │
│  │  FieldOpsVM │ TeamVM │ SecurityVM │ AIVM                         │   │
│  └──────────────────────┬───────────────────────────────────────┘   │
│                         │                                            │
│  ┌──────────────────────▼───────────────────────────────────────┐   │
│  │              BRIDGE LAYER (JNI / UniFFI / Protobuf)             │   │
│  │                                                                │   │
│  │  initEngine() │ searchRecords() │ batchSearch() │ reverseSearch()│   │
│  │  fuzzyMatch() │ crossFieldSearch() │ getGraph()   │ getRecord()   │   │
│  │  saveRecord() │ checkWatchlist() │ exportPdf()   │ exportQr()     │   │
│  │  detectAnomalies() │ predictLinks() │ runOcr()   │ runFaceDetect()│   │
│  │  runNer() │ analyzeCdr() │ detectSimSwap() │ traceImei()         │   │
│  │  flowUpi() │ detectMules() │ findBenami() │ correlateUsernames()  │   │
│  │  breachLookup() │ trackDeviceFingerprint() │ setupGeofence()      │   │
│  │  proximityAlert() │ voiceToText() │ syncP2p() │ checkRoles()      │   │
│  │  logActivity() │ selfDestruct() │ tamperCheck() │ deadMansSwitch()│   │
│  └──────────────────────┬───────────────────────────────────────┘   │
│                         │ Native Call (JNI)                           │
└─────────────────────────┼─────────────────────────────────────────────┘
                          │
┌─────────────────────────▼─────────────────────────────────────────────┐
│              ⚙️ RUST NATIVE ENGINE (libdb_core.so)                   │
│                                                                       │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────┐  ┌─────────┐  │
│  │ Shard       │  │ Search       │  │ ZSTD          │  │ Graph   │  │
│  │ Manager     │  │ Engine       │  │ Codec         │  │ Resolver│  │
│  │ (part_*.db) │  │ (FTS5+rayon) │  │ (compress/de) │  │ (BFS)   │  │
│  └──────┬──────┘  └──────┬───────┘  └───────┬───────┘  └────┬────┘  │
│         │                │                  │               │         │
│  ┌──────▼──────┐  ┌──────▼───────┐  ┌───────▼───────┐  ┌───▼────┐  │
│  │ Community   │  │ Temporal     │  │ Comparison      │  │ Ego    │  │
│  │ (Louvain)   │  │ Graph        │  │ (overlay)       │  │ Network│  │
│  └─────────────┘  └──────────────┘  └───────────────┘  └────────┘  │
│                                                                       │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────┐  ┌─────────┐  │
│  │ Anomaly     │  │ Predictive   │  │ CDR           │  │ SIM Swap│  │
│  │ Detection   │  │ Link (GNN)   │  │ Analysis      │  │ Timeline│  │
│  └──────┬──────┘  └──────┬───────┘  └───────┬───────┘  └────┬────┘  │
│         │                │                  │               │         │
│  ┌──────▼──────┐  ┌──────▼───────┐  ┌───────▼───────┐  ┌───▼────┐  │
│  │ IMEI Track  │  │ Financial    │  │ Benami        │  │ Digital │  │
│  │             │  │ (UPI flow)   │  │ Finder        │  │ Footprint│  │
│  └──────┬──────┘  └──────┬───────┘  └───────┬───────┘  └────┬────┘  │
│         │                │                  │               │         │
│  ┌──────▼──────┐  ┌──────▼───────┐  ┌───────▼───────┐  ┌───▼────┐  │
│  │ Face        │  │ NER          │  │ Voice-to-Text │  │ P2P    │  │
│  │ Recognition │  │ (spaCy-like) │  │ (cpal+MLKit)  │  │ Sync   │  │
│  └──────┬──────┘  └──────┬───────┘  └───────┬───────┘  └────┬────┘  │
│         │                │                  │               │         │
│  ┌──────▼──────┐  ┌──────▼───────┐  ┌───────▼───────┐  ┌───▼────┐  │
│  │ Watchlist   │  │ Delta Sync   │  │ Identity      │  │ Security│  │
│  │ Engine      │  │ (local_edits)│  │ Scorer        │  │ Engine  │  │
│  │ (Tripwire)  │  │              │  │ (duplicate %) │  │         │  │
│  └─────────────┘  └──────────────┘  └───────────────┘  │(self-destruct││
│                                                        │tamper,QR,   ││
│                                                        │steganography││
│                                                        └─────────────┘│
│                                                                       │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────┐                │
│  │ Encryption  │  │ Audit Log    │  │ Role-Based    │                │
│  │ (AES-256)   │  │ (integrity)  │  │ Access        │                │
│  └─────────────┘  └──────────────┘  └───────────────┘                │
│                                                                       │
└─────────────────────────┬─────────────────────────────────────────────┘
                          │
           ┌──────────────┼──────────────┐
           ▼              ▼              ▼
    ┌─────────────┐ ┌─────────────┐ ┌─────────────┐
    │ 💾 USB-C SSD│ │ 💾 SD Card  │ │ 📱 Internal   │
    │ Shards      │ │ Shards      │ │ local_edits   │
    │ (part_01.db │ │ (part_01.db │ │ .db           │
    │  ...        │ │  ...        │ │ (encrypted)   │
    │ part_N.db)  │ │ part_N.db)  │ │               │
    └─────────────┘ └─────────────┘ └─────────────┘
                    │
                    ▼
           ┌─────────────────┐
           │ 📱 Room DB      │
           │ (app-private)   │
           │ watchlist.db    │
           │ cases.db        │
           │ audit_log.db    │
           └─────────────────┘
```

---

## Layer Details

### 1. UI Layer (Presentation)

| Component | Responsibility |
|-----------|---------------|
| **Jetpack Compose** | Declarative UI framework |
| **Material 3** | Design system (dark theme optimized) |
| **Canvas API** | Force-directed graph rendering, community view, temporal graph |
| **Compose MultiWindow** | Split-screen for case board collaboration |
| **Navigation Compose** | 34+ screen navigation (search, graph, map, cases, AI, financial, digital, field ops, team, security) |
| **Coil** | Image loading (profile photos, graph screenshots) |

### 2. ViewModel Layer (Business Logic)

| ViewModel | Responsibility |
|-----------|---------------|
| **SearchVM** | Normal, batch, reverse, fuzzy, cross-field search; history & saved searches |
| **ProfileVM** | Record view, edit, identity score, duplicate probability |
| **GraphVM** | BFS hops, Louvain communities, temporal, comparison, ego network |
| **MapVM** | Offline pins, heatmap, geofence, proximity, migration trail |
| **CaseVM** | Case boards, pin/link/annotate, hypothesis sandbox, shared boards |
| **DashboardVM** | Intelligence stats, anomalies, charts |
| **AnomalyVM** | Auto-flag detection (hoarding, impossible address, rotation, hub) |
| **AIVM** | Predictive links (GNN), face recognition, NER, duplicate score |
| **FinancialVM** | UPI flow, money mule, benami, multi-bank, GST/PAN |
| **DigitalVM** | Username correlation, breach DB, device fingerprint, dark web |
| **FieldOpsVM** | Geofence, proximity, field reports, voice-to-text, GPS pin |
| **TeamVM** | P2P sync, role-based access, activity log, task assignment |
| **SecurityVM** | Self-destruct, dead man's switch, tamper detection, steganography, QR share |

### 3. Bridge Layer (JNI / UniFFI / Protobuf)

**Core Functions (Kotlin → Rust):**

```kotlin
// Search & Records
external fun initEngine(ssdPath: String): Boolean
external fun searchRecords(query: String, limit: Int): String           // JSON array
external fun batchSearch(numbers: List<String>): String                 // JSON results table
external fun reverseSearch(field: String, value: String): String        // ALL persons linked
external fun fuzzyMatch(query: String, threshold: Float): String        // typo-tolerant
external fun crossFieldSearch(tokens: List<String>): String             // auto field detect
external fun getRecordById(rowId: Long): String                         // JSON object
external fun saveOrUpdateRecord(userJson: String): Boolean
external fun getSearchHistory(): String
external fun saveSearch(query: String): Boolean
external fun toggleBookmark(recordId: Long): Boolean

// Graph
external fun getGraph(nodeId: Long, maxHops: Int): String               // Graph JSON
external fun detectCommunities(): String                                // Louvain
external fun getTemporalGraph(nodeId: Long, years: List<Int>): String   // time-based
external fun compareGraphs(caseA: List<Long>, caseB: List<Long>): String // overlay
external fun getEgoNetwork(nodeId: Long, maxLevel: Int): String         // concentric
external fun getGraphScreenshot(nodeId: Long): ByteArray                // image bytes

// AI/ML
external fun detectAnomalies(): String                                  // auto-flag JSON
external fun predictLinks(nodeA: Long, nodeB: Long): Float              // GNN probability
external fun runFaceDetection(imageBytes: ByteArray): String            // match result
external fun runNer(text: String): String                               // extracted entities
external fun duplicateProbability(idA: Long, idB: Long): Float          // 0-100%

// Communications
external fun analyzeCdr(csvPath: String): String                        // CDR analysis
external fun detectSimSwap(mobile: String): String                      // timeline
external fun traceImei(imei: String): String                            // device history

// Financial
external fun flowUpi(transactions: String): String                      // money flow graph
external fun detectMoneyMules(): String                                 // patterns
external fun findBenamiNetworks(): String                               // benami alerts
external fun multiBankLinkMap(): String                                 // account mapper
external fun gstPanCrossRef(): String                                   // cross-reference

// Digital
external fun correlateUsernames(username: String): String               // cross-platform
external fun breachLookup(email: String): String                        // offline hash DB
external fun trackDeviceFingerprint(personId: Long): String             // device changes

// Field Ops
external fun setupGeofence(center: String, radiusM: Int): String
external fun proximityAlert(suspectA: Long, suspectB: Long): String
external fun voiceToText(audioBytes: ByteArray): String                 // field notes
external fun gpsPinDrop(lat: Double, lng: Double, recordId: Long)

// Team
external fun syncP2p(peerId: String, data: String): String              // WiFi Direct + CRDT
external fun checkUserRole(userId: String): String                      // admin/analyst/viewer
external fun logActivity(action: String, userId: String, detail: String)// audit trail
external fun assignTask(caseId: Long, assignee: String): String

// Security
external fun selfDestructTimer(days: Int): Boolean
external fun deadMansSwitch(days: Int): Boolean
external fun tamperCheck(): String                                      // screenshot, root, etc.
external fun steganographyUnlock(secretCode: String): Boolean
external fun generateEncryptedQr(recordId: Long): ByteArray             // QR bytes
external fun decryptEncryptedQr(qrBytes: ByteArray): String
```

### 4. Rust Native Engine Modules

#### Search Engine
- Rust engine queries **all discovered shards** (lazy LRU pool)
- Batch search: parallel queries per number, merge into results table
- Reverse search: invert index lookup by address/father/email
- Fuzzy matching: Jaccard + Token Sort Ratio via `strsim`
- Cross-field: token classification (name vs pincode vs operator)
- Search history + saved searches: stored in Room DB, synced via delta layer

#### Graph Resolver (BFS)
```
Level 0: Search node (mobile: 9999999891)
    │
Level 1: Direct links (alt_mobile, email, father+pincode)
    │
Level 2: Reverse lookup (same alt_number, same address)
    │
Level 3: Extended network (family members, shared contacts)
```
- Louvain community detection via `petgraph`
- Temporal graph: time-sliced adjacency via `chrono`
- Graph comparison: set intersection of nodes/edges
- Ego network: BFS from single node with level-based layout
- Graph screenshot: render to `image` crate buffer → PNG bytes

#### Anomaly Detection Engine
- Number Hoarding: 1 person → 6+ active mobiles
- Address Impossible: 2+ SIMs with addresses >500km apart, same date
- Identity Rotation: 1 mobile → 4+ name variants
- Hub Address: 1 address → 47+ different people

#### Predictive Link Analysis (GNN)
- Offline Graph Neural Network via `tch` (LibTorch) or heuristic scoring
- Features: shared alt circle, father name similarity, adjacent pincode
- Output: probability score 0-100%

#### CDR Analysis Engine
- Parse CDR CSV via `csv` crate
- Top 10 called numbers, frequency heatmap, unusual patterns
- CDR network graph: call edges between numbers

#### SIM Swap Timeline
- Track owner/operator/address changes per mobile over time
- Alert: 3+ identity changes in 8 months

#### IMEI Tracking
- Link IMEI → device model → numbers over time
- Detect device sharing across different people

#### Financial Intelligence
- UPI flow graph: money movement with circular/funnel alerts
- Money mule: funnel, layering, smurfing pattern detection
- Benami: income-asset mismatch scoring
- Multi-bank: account linking across banks
- GST/PAN: cross-reference tax IDs

#### Digital Footprint
- Username correlation: cross-platform handle matching
- Email breach: offline SHA-256 hash lookup (~5 GB compressed)
- Device fingerprint: device model + IP + location over time

#### Face Recognition
- ML Kit Face Detection (offline) → face embedding
- Compare against stored embeddings in database
- MobileFaceNet model (~5 MB on-device)

#### NER (Named Entity Recognition)
- Extract name, mobile, address, Aadhaar, PAN from free text
- Regex + ML Kit text recognition

#### Voice-to-Text
- `cpal` for audio capture, `symphononia` for Opus compression
- Android Speech-to-Text or ML Kit for transcription
- Auto-extract: location, landmark, vehicle, description

#### Team Collaboration (P2P)
- WiFi Direct via `WifiP2pManager` (Android framework)
- NSD for peer discovery
- CRDT (Conflict-Free Replicated Data Types) for merge conflict resolution
- AES-256-GCM encrypted traffic
- Role-Based Access: schema/reference only (Admin / Analyst / Viewer) — not enforced at runtime in the single-operator client

#### Activity Log (Audit Trail)
- Every action: who, what, when, which record
- Stored in `audit_log.db` (Room)
- Optional STARK proof via `winterfell` for integrity

#### Security Engine
Design targets — none of the following are implemented in the current build;
the corresponding screens report unavailable/not implemented instead of fake
verdicts. Screen-capture protection is only Android `FLAG_SECURE`.
- Self-Destruct Timer: auto-wipe after X days of no login
- Dead Man's Switch: auto-wipe if no login for 7 days
- Tamper Detection: screenshot block, screen record block, root/magisk/xposed/frida detection, ADB block, USB block
- Steganography: calculator icon + secret code unlock
- Encrypted QR Share: AES-256 record export → QR code

#### Encryption & Storage
- SQLCipher (AES-256-CBC) for shards
- Android Keystore for key storage
- ZSTD compression for record payloads
- EncryptedSharedPreferences for settings/decoy PIN

---

## Data Flow — Search Query

```
User types "Rajesh Kumar"
        │
        ▼
SearchScreen.kt → SearchViewModel.kt
        │ (debounce 300ms)
        ▼
RustBridge.searchRecords("Rajesh Kumar", 50)
        │ (JNI call)
        ▼
search_engine.rs → derived index + all discovered shards
        │
        ├── Shard 01: FTS5 MATCH 'Rajesh Kumar' → 12 results
        ├── Shard 02: FTS5 MATCH 'Rajesh Kumar' → 8 results
        ├── ...
        └── Shard N: FTS5 MATCH 'Rajesh Kumar' → 5 results
        │
        ▼ (merge + sort by relevance + limit 50)
        │
zstd_codec.rs → decompress each ZSTD payload → JSON
        │
        ▼
Return JSON array to Kotlin → StateFlow update → UI recompose
        │
        ▼
SearchScreen shows 50 ProfileCards with results
```

---

## Data Flow — Graph Generation

```
User taps "Show Graph" on a profile
        │
        ▼
GraphViewModel → RustBridge.getGraph(nodeId=12345, maxHops=3)
        │
        ▼
graph_resolver.rs:
  1. Fetch root node record
  2. Extract linking fields (mobile, alt_mobile, email, father+pin)
  3. BFS Level 1: Search each field across related shards
  4. BFS Level 2: For each Level 1 result, extract & search again
  5. BFS Level 3: Repeat (with visited-set to avoid cycles)
  6. centrality.rs: Calculate betweenness for each node
  7. watchlist.rs: Check if any node matches watchlist
        │
        ▼
Return graph JSON: { nodes: [...], edges: [...], alerts: [...] }
        │
        ▼
GraphScreen.kt → Canvas draws force-directed layout
  - Red nodes = high centrality (Kingpin)
  - Flashing nodes = watchlist collision
  - Dotted edges = hypothesis links
  - Purple edges = AI predicted links
```

---

## Data Flow — Anomaly Detection

```
Background scheduler (every 24h or on demand)
        │
        ▼
anomaly_engine.rs:
  1. Scan all records for Number Hoarding (1 person → 6+ SIMs)
  2. Scan for Address Impossible (800km apart, same date)
  3. Scan for Identity Rotation (4+ name changes per mobile)
  4. Scan for Hub Address (47+ people at 1 address)
        │
        ▼
Flag anomalies with severity (HIGH/MEDIUM/LOW)
        │
        ▼
Return JSON alerts to Kotlin → DashboardVM → UI
        │
        ▼
Dashboard shows: 🔴 5 Hoarders, 🟡 12 Address Impossible, ...
```

---

## Data Flow — P2P Team Sync

```
Agent A edits case board (offline)
        │
        ▼
CaseVM → RustBridge.syncP2p(peerId="AgentB", data=CRDT patch)
        │
        ▼
WiFi Direct connection established (NSD discovery)
        │
        ▼
AES-256-GCM encrypted transport
        │
        ▼
Agent B receives patch → CRDT merge (conflict-free)
        │
        ▼
Agent B UI updates → StateFlow → recompose
        │
        ▼
Activity log: "Agent A updated case #7"
```

---

## Storage Architecture

```
USB-C SSD (exFAT / ext4)
├── part_01.db          (~2.3 GB, ~7.4 Cr rows)
├── part_02.db
├── ...
└── part_NNNNN.db

Phone Internal Storage (app-private, encrypted)
├── local_edits.db      (user edits, tags, notes)
├── watchlist.db        (tracked numbers/names)
├── cases.db            (investigation boards)
├── audit_log.db        (version history, who did what)
└── EncryptedSharedPreferences (settings, decoy PIN, self-destruct config)

Room DB (app-private)
├── search_history table
├── saved_searches table
├── bookmarks table
├── user_roles table
└── sync_queue table (for P2P pending changes)
```

---

## Security Architecture

```
┌────────────────────────────────┐
│        Lock Screen             │
│  ┌──────────┐ ┌──────────┐    │
│  │ Real PIN │ │ Decoy PIN│    │
│  │ (1234)   │ │ (5678)   │    │
│  └────┬─────┘ └────┬─────┘    │
│       │             │          │
│       ▼             ▼          │
│  Full Database   Dummy         │
│  (all shards)    Phonebook     │
│  + All features  (fake data)   │
└────────────────────────────────┘

Self-Destruct Timer:
  Day 1-29: Normal operation
  Day 30: Warning notification
  Day 31: Auto-wipe (delete dbs, overwrite 3×, reset)

Dead Man's Switch:
  No login for 7 days → Auto-wipe

Tamper Detection:
  ❌ Screenshot blocked (FLAG_SECURE)
  ❌ Screen recording blocked
  ❌ Recent Apps blank preview
  ❌ ADB debugging blocked
  ❌ USB data transfer blocked
  🚨 Root/Magisk → Warning
  🚨 Xposed/Frida → Refuse DB open
  🚨 Debugger attached → Auto-lock + RAM wipe

Steganography Mode:
  App icon = Calculator + working calculator
  Secret code "8523=" → transforms to FBI app
  → Biometric → Full access

Encrypted QR Share:
  Record data → AES-256 encrypt → QR code
  Scan → Decrypt → Import to local DB

On Screen Lock / App Close:
  → zero_fill() all decompressed ZSTD buffers in RAM
  → clear search history from memory
  → drop all SQLite connections
```

---

## Security Architecture (Expanded)

```
┌─────────────────────────────────────────────────────────┐
│                    🔐 SECURITY LAYERS                    │
├─────────────────────────────────────────────────────────┤
│  Layer 1: App Access                                      │
│    • Real PIN → Full database + all features             │
│    • Decoy PIN → Fake phonebook (500 dummy contacts)     │
│    • Panic PIN → Wipe local_edits + cases + watchlist    │
│    • Biometric (fingerprint)                             │
│                                                           │
│  Layer 2: Database Encryption                             │
│    • SQLCipher AES-256-CBC on shards                     │
│    • Android Keystore for key storage                    │
│    • ZSTD compression + encryption                       │
│                                                           │
│  Layer 3: In-Memory Protection                            │
│    • Zero-fill on dealloc (memset 0)                     │
│    • Clear FTS5 query cache                              │
│    • Drop SQLite WAL pages from memory                   │
│    • Clear ViewModel state                               │
│    • Clear clipboard                                     │
│                                                           │
│  Layer 4: Anti-Tamper                                     │
│    • FLAG_SECURE (no screenshot/recording)               │
│    • Root/Magisk/Xposed/Frida detection                  │
│    • ADB/USB blocking when app open                      │
│    • Debugger attached → auto-lock + RAM wipe            │
│                                                           │
│  Layer 5: Self-Destruct                                   │
│    • Timer: auto-wipe after X days no login              │
│    • Dead Man's Switch: 7 days → wipe                    │
│    • 3-pass random overwrite                             │
│                                                           │
│  Layer 6: Steganography                                   │
│    • Calculator icon + secret code                       │
│    • Hidden from casual inspection                       │
│                                                           │
│  Layer 7: Secure Sharing                                  │
│    • AES-256 encrypted QR code                           │
│    • No internet, no file transfer, no trace             │
└─────────────────────────────────────────────────────────┘
```