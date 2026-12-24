# ⚡ Workflow — FBI Intelligence App

## Development Workflow

---

## 1. Environment Setup

### Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| **Android Studio** | Koala+ | [developer.android.com](https://developer.android.com/studio) |
| **Rust** | 1.78+ | `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \| sh` |
| **Android NDK** | r26+ | Android Studio → SDK Manager → NDK |
| **Cargo NDK** | Latest | `cargo install cargo-ndk` |
| **Git** | 2.40+ | System package manager |

### Rust Android Targets Setup

```bash
# ARM64 (main target — most modern phones)
rustup target add aarch64-linux-android

# Optional: ARMv7 (older phones)
rustup target add armv7-linux-androideabi

# Optional: x86_64 (emulator)
rustup target add x86_64-linux-android

# Install cargo-ndk for easy cross-compilation
cargo install cargo-ndk
```

### Environment Variables

```bash
# Add to ~/.bashrc or ~/.zshrc
export ANDROID_HOME=$HOME/Android/Sdk
export ANDROID_NDK_HOME=$ANDROID_HOME/ndk/26.1.10909125
export PATH=$PATH:$ANDROID_HOME/platform-tools
```

---

## 2. Build Workflow

### Rust Core Build (libdb_core.so)

```bash
# Navigate to Rust project
cd rust-core/

# Build for Android ARM64 (Release mode)
cargo ndk -t arm64-v8a -o ../app/src/main/jniLibs/ build --release

# This generates:
# → app/src/main/jniLibs/arm64-v8a/libdb_core.so
```

### Full Build Script (`scripts/build_android.sh`)

```bash
#!/bin/bash
set -e

echo "🔧 Building Rust core..."
cd rust-core
cargo ndk -t arm64-v8a -o ../app/src/main/jniLibs/ build --release
echo "✅ libdb_core.so built"

echo ""
echo "📱 Building Android APK..."
cd ..
./gradlew assembleRelease
echo "✅ APK built: app/build/outputs/apk/release/app-release.apk"

echo ""
echo "📊 Build Summary:"
ls -lh app/src/main/jniLibs/arm64-v8a/libdb_core.so
ls -lh app/build/outputs/apk/release/app-release.apk
```

### Build Commands Quick Reference

```bash
# Rust only (debug)
cargo ndk -t arm64-v8a -o ../app/src/main/jniLibs/ build

# Rust only (release, optimized)
cargo ndk -t arm64-v8a -o ../app/src/main/jniLibs/ build --release

# Android APK (debug)
./gradlew assembleDebug

# Android APK (release)
./gradlew assembleRelease

# Full build (Rust + Android)
./scripts/build_android.sh

# Run tests
cd rust-core && cargo test
./gradlew test
```

---

## 3. Development Cycle

```
┌──────────────────────────────────────────────┐
│                                              │
│   ┌──────────┐    ┌──────────┐    ┌──────┐  │
│   │  Code    │───▶│  Build   │───▶│ Test │  │
│   │  Change  │    │  (Rust+  │    │      │  │
│   │          │    │  Kotlin) │    │      │  │
│   └──────────┘    └──────────┘    └──┬───┘  │
│        ▲                             │      │
│        │         ┌──────────┐        │      │
│        └─────────│  Debug   │◀───────┘      │
│                  │  & Fix   │               │
│                  └──────────┘               │
│                                              │
└──────────────────────────────────────────────┘
```

### Daily Development Flow

1. **Rust changes** → `cargo ndk build` → test with `cargo test`
2. **Kotlin UI changes** → Hot reload via Android Studio
3. **JNI bridge changes** → Full rebuild required (Rust + Kotlin)
4. **Test on device** → Connect phone with SSD → Run debug APK

---

## 4. Testing Strategy

### Unit Tests (Rust)

```bash
cd rust-core

# Run all tests
cargo test

# Run specific module tests
cargo test search_engine
cargo test graph_resolver
cargo test zstd_codec
cargo test anomaly_detector
cargo test predictive_links
cargo test cdr_analyzer
cargo test financial_engine
cargo test p2p_sync
cargo test security_engine

# Run with output
cargo test -- --nocapture
```

### Test Categories

| Layer | Type | Tool | Location |
|-------|------|------|----------|
| **Rust Engine** | Unit tests | `cargo test` | `rust-core/tests/` |
| **Rust Engine** | Benchmark | `cargo bench` | `rust-core/benches/` |
| **JNI Bridge** | Integration | Android Instrumented | `app/src/androidTest/` |
| **Kotlin UI** | Unit tests | JUnit + Mockk | `app/src/test/` |
| **Kotlin UI** | UI tests | Compose Testing | `app/src/androidTest/` |
| **Full E2E** | Manual | Device + SSD | Physical device |

### Test Database

```bash
# Create a small test database (1000 records) for development
python3 scripts/create_test_db.py --records 1000 --output data/sample_records.db

# Test with single shard first, then scale to the full shard count
```

---

## 5. Database Preparation Workflow

### Step 1: Download Parquet from HuggingFace

```bash
# This runs on a server/PC (not phone) — needs 64+ GB disk
python3 scripts/parquet_to_shards.py \
    --source "hf://datasets/<repo>/data.parquet" \
    --output-dir ./shards/ \
    --num-parts 120 \
    --workers 4
```

### Step 2: Upload Shards to HuggingFace (Backup)

```bash
# Automatic via parquet_to_shards.py
# Each shard uploaded to HF dataset repo after creation
```

### Step 3: Copy to SSD/SD Card

```bash
# Copy all shards to USB-C SSD
cp shards/part_*.db /media/usb-ssd/fbi_data/

# Verify
ls -lh /media/usb-ssd/fbi_data/
# part_01.db  2.3G
# part_02.db  2.3G
# ...
# part_00120.db  ~0.8G
# Total: ~55 GB
```

### Step 4: Connect to Phone

```
USB-C SSD → Phone (OTG)
    or
SD Card → Phone SD slot

App detects storage automatically via SsdDetector.kt
```

---

## 6. Data Enrichment Workflow

### Adding New Dataset

```
New Dataset (CSV/Excel/JSON)
        │
        ▼
scripts/data_merger.py
        │
        ├── 1. Parse input file
        ├── 2. Map columns to schema
        ├── 3. Match by mobile/name/ID
        ├── 4. Merge into existing records
        ├── 5. Update FTS5 index
        └── 6. Re-compress ZSTD payloads
        │
        ▼
Updated shard files (part_XX.db)
```

### Enrichment Sources (Future)

| Source | Match Key | New Fields Added |
|--------|-----------|-----------------|
| Truecaller dump | Mobile number | truecaller_name |
| Social media scrape | Name + City | insta_id, fb_url |
| Vehicle DB | Name + Address | vehicle_rc_numbers |
| EPFO/PAN | Name + DOB | uan_epfo_no, pan_number |
| Voter ID dump | Name + Father + Area | voter_epic_no |
| CDR datasets | Mobile number | call_history, duration |
| UPI transaction logs | UPI ID | transaction_amount, counterparty |
| Breach databases | Email hash | breach_source, year |
| Device fingerprint DB | IMEI | device_model, first_seen |

---

## 7. Release Workflow

```
Feature Branch
    │
    ├── cargo test (Rust)
    ├── ./gradlew test (Kotlin)
    │
    ▼
Pull Request → Code Review
    │
    ▼
Merge to main
    │
    ▼
./scripts/build_android.sh (Release build)
    │
    ▼
Sign APK (release keystore)
    │
    ▼
Test on physical device + SSD
    │
    ▼
Tag release (v1.0.0, v1.1.0, etc.)
    │
    ▼
Distribute APK (direct install, no Play Store)
```

### Version Naming & Feature Roadmap

```
v1.0.0 — Core Foundation (Phase 2)
   ├── FTS5 Search (all shards)
   ├── Multi-Filter Builder (Pincode, State, Operator)
   ├── Regex & Wildcard Pattern
   ├── Full Record View (Master Profile Card)
   ├── Record Edit + Save (ZSTD re-compress)
   ├── Multi-Hop BFS (3 levels deep)
   ├── Force-Directed Interactive Canvas
   ├── Shortest Path Finder
   ├── AES-256 / SQLCipher Encryption
   ├── Biometric Unlock
   ├── Zero-Trace RAM Wipe
   └── Delta Sync Layer (local_edits.db)

v1.1.0 — Graph & Investigation (Phase 3)
   ├── Tap-to-Expand (Infinite Hop)
   ├── Kingpin Detection (Betweenness Centrality)
   ├── Ghost/Burner Node Alert (6+ SIMs)
   ├── Watchlist + Collision Alert (Tripwire)
   ├── Common Denominator Finder
   ├── Case Board (Pin, Link, Annotate)
   ├── Hypothesis Sandbox (What-If links)
   └── Identity Morphing Score (0-100%)

v1.2.0 — Security & Mapping (Phase 4-5)
   ├── Duress / Decoy PIN
   ├── Duress / Decoy PIN
   ├── Version History / Audit Log
   ├── Offline Pincode Geo-Mapper
   ├── Cluster Heatmap
   ├── Migration/Movement Trail on Map
   ├── Phonetic Search (Hindi Soundex)
   └── Bulk CSV / Excel / VCF Importer

v1.3.0 — Intelligence & Reports (Phase 6)
   ├── OCR Camera Search (ML Kit)
   ├── One-Tap Dossier PDF Export
   └── Import/Export suite complete

v2.0.0 — Advanced Intelligence (NEW FEATURES — 50+)
   🔍 Search+:
   ├── Batch Search (100 numbers at once)
   ├── Reverse Search (Address/Father → ALL persons)
   ├── Fuzzy Address Matching (typo tolerant)
   ├── Cross-Field Smart Search
   ├── Search History + Saved Searches
   └── Bookmark / Favorites

   🕸️ Graph+:
   ├── Community Detection (Louvain Algorithm)
   ├── Temporal Graph (time-based changes)
   ├── Graph Comparison (2 networks overlay)
   ├── Cluster Auto-Detection + Naming
   ├── Ego Network (person-centric view)
   └── Graph Screenshot + Share

   🤖 AI/ML:
   ├── Predictive Link Analysis (GNN offline)
   ├── Anomaly Detection (auto-flag patterns)
   ├── Face Recognition (offline photo match)
   ├── NER — Named Entity Recognition
   ├── Duplicate Probability Score (ML-based)
   └── Auto-Categorize Records (Student/Business/Govt)

   📞 Comms:
   ├── CDR Analysis (Call Detail Records)
   ├── SIM Swap Detection Timeline
   ├── Tower/Cell Location Mapping
   ├── IMEI Tracking (device change detection)
   └── Telecom Circle Migration Pattern

   💰 Financial:
   ├── UPI Transaction Flow Graph
   ├── Money Mule Detection
   ├── Benami Network Finder
   ├── Multi-Bank Account Link Mapper
   └── GST/PAN Cross-Reference

   🌐 Digital:
   ├── Username Correlation (cross-platform)
   ├── Email Breach Database (offline hash lookup)
   ├── Device Fingerprint Tracker
   ├── Dark Web Mention Scanner (offline dump)
   └── Social Media Activity Timeline

   👥 Team:
   ├── Multi-User Encrypted P2P Sync (WiFi Direct)
   ├── Role-Based Access (Admin/Analyst/Viewer)
   ├── Shared Case Boards (real-time collaboration)
   ├── Activity Log (audit trail)
   └── Task Assignment on Case Board

   🎯 Field Ops:
   ├── Geofence Alert
   ├── Proximity Alert
   ├── Field Report Template
   ├── Voice-to-Text Field Notes
   └── Live GPS Pin Drop + Attach to Record

   📊 Reports:
   ├── Intelligence Dashboard (stats + charts)
   ├── Auto-Generated Intel Report
   ├── Timeline Visualization (life events)
   ├── Network Statistics (density, diameter, clusters)
   └── Comparative Analysis Report (2 persons side-by-side)

   🔐 Security+:
   ├── Self-Destruct Timer (auto-wipe after X days)
   ├── Tamper Detection (screenshot/screen record block)
   ├── Steganography Mode (calculator icon)
   ├── Dead Man's Switch (7 days no login → wipe)
   └── Encrypted QR Share (record share via QR)

### Recommended Implementation Priority

#### v2.0 (Must Have — Pehle Banao)
1. Batch Search
2. Reverse Search
3. Community Detection
4. Anomaly Detection
5. Intelligence Dashboard
6. Tamper Detection

#### v2.5 (Should Have — Jaldi Banao)
7. Temporal Graph
8. CDR Analysis
9. SIM Swap Detection
10. Username Correlation
11. Timeline Visualization
12. Voice-to-Text Field Notes

#### v3.0 (Nice to Have — Baad Mein)
13. Face Recognition
14. UPI Transaction Flow
15. Multi-User P2P Sync
16. Geofence Alert
17. Steganography Mode
18. Self-Destruct Timer

---

## 8. Git Workflow

```bash
# Branch naming
feature/search-engine
feature/graph-resolver
feature/case-board
feature/anomaly-detection
feature/p2p-sync
feature/financial-intel
feature/digital-footprint
feature/field-ops
feature/security-hardening
bugfix/shard-connection-leak
release/v2.0.0

# Commit message format
feat: add batch search across 100 numbers
feat: add Louvain community detection
feat: add anomaly detection engine
fix: handle ZSTD decompress error for corrupted blobs
perf: optimize graph BFS with visited-set pruning
docs: update architecture diagram for 80+ features
test: add anomaly_detector benchmark tests
```

---

## 9. Debugging Tips

### Rust Native Crashes

```bash
# Get stack trace from Android logcat
adb logcat -s "RustPanic" "db_core" "System.err"

# Build with debug symbols for better traces
cargo ndk -t arm64-v8a build  # (debug mode, not --release)
```

### JNI Issues

```bash
# Common errors:
# - java.lang.UnsatisfiedLinkError → .so not in jniLibs/
# - SIGABRT → JNI function signature mismatch
# - SIGSEGV → Null pointer in Rust/C layer

# Check .so is loaded
adb logcat | grep "loadLibrary"
```

### Performance Profiling

```bash
# Android Studio Profiler
# → CPU: Check Rust native thread usage
# → Memory: Monitor native (non-JVM) allocation
# → Energy: Check SSD read I/O patterns

# Rust benchmarks
cd rust-core
cargo bench
```

### P2P Sync Debugging

```bash
# Check WiFi Direct discovery
adb logcat -s "WifiP2pManager" "NsdManager"

# Check CRDT merge conflicts
adb logcat -s "CRDT" "P2PSync"
```

---

## 10. Folder Sync & Backup

```bash
# Backup important files
./scripts/backup.sh

# Sync shards to new SSD
rsync -avh --progress /old-ssd/fbi_data/ /new-ssd/fbi_data/

# Verify shard integrity
python3 scripts/verify_shards.py --dir /ssd/fbi_data/
```