# 🔍 FBI — Field-Based Intelligence App

> **Offline-First Investigative Intelligence System for Android**

## ⚠️ CURRENT BUILD STATUS — READ THIS FIRST

This build has **no mock results in the real (core) modules**:

| Module set | Data source | What the user sees |
|---|---|---|
| Search, Dossier (Profile), Relationship Graph, Record Edit | **Real SQLite shards** via `libdb_core.so` | Real records, real edges, real save. If shards/config are missing: `DATA UNAVAILABLE`, never sample data. |
| All other 60 modules | **No real source connected** | UI is retained, but every screen shows a permanent `DEMO DATA — NOT REAL INTELLIGENCE` banner. Those results are **not evidence**. |

The native library is **not** shipped in this repository. Follow [REAL_DATA_SETUP.md](./REAL_DATA_SETUP.md) to build it and point the app at your own shards. All builds and on-device behaviour are UNVERIFIED in the audit environment (no Rust/Android toolchain was available there).

## Overview

FBI (Field-Based Intelligence) ek high-performance Android application hai jo **1.78 Billion Indian telecom records** ko offline search, visualize, aur analyze karne ke liye design kiya gaya hai. Yeh app investigative agencies ke kaam ke tarike se inspired hai — jaise Palantir Gotham, IBM i2 Analyst's Notebook, aur Maltego.

## Key Highlights

- 🚀 **Fast Search** — SQLite shards mein derived word FTS5 + fuzzy search
- 🔄 **80+ Features** — 30 core + 50+ advanced (batch, reverse, fuzzy, AI/ML, financial, digital, team, field ops, reports, security+)
- 🕸️ **Relationship Graph** — Multi-hop BFS + Louvain communities + temporal + comparison + ego network
- 🧠 **AI/ML Intelligence** — Predictive links (GNN), anomaly detection, face recognition, NER, duplicate scoring
- 💰 **Financial Intel** — UPI flow, money mule, benami, multi-bank, GST/PAN cross-reference
- 🌐 **Digital Footprint** — Username correlation, breach DB, device fingerprint, dark web scanner
- 👥 **Team Collaboration** — P2P WiFi Direct sync, role-based access, activity log, shared case boards
- 🎯 **Field Ops** — Geofence, proximity, voice-to-text notes, live GPS pin drop
- 📊 **Reports** — Intelligence dashboard, timeline visualization, comparative analysis, auto-generated intel reports
- 🔐 **Military-Grade Security** — AES-256 encryption, Decoy PIN, RAM wipe, self-destruct, tamper detection, steganography, encrypted QR share
- 📱 **100% Offline** — Koi internet nahi chahiye, USB-C SSD/SD card se chalta hai

## Quick Links

| Document | Description |
|----------|-------------|
| [Architecture](./ARCHITECTURE.md) | System design, layers, aur data flow |
| [Features](./NEW_FEATURES.md) | **80+ features** — merged core + advanced feature list |
| [Tech Stack](./TECH_STACK.md) | Technologies aur libraries used |
| [Design](./DESIGN.md) | UI/UX design guidelines aur 34+ screen designs |
| [Workflow](./WORKFLOW.md) | Development workflow, build process, aur roadmap (v1.0 → v3.0) |

## System Requirements

| Component | Minimum | Recommended |
|-----------|---------|-------------|
| **Android Version** | 10 (API 29) | 13+ (API 33) |
| **RAM** | 4 GB | 8 GB |
| **Storage (App)** | 100 MB | 200 MB |
| **External Storage** | 64 GB SD Card | 128 GB+ USB-C SSD |
| **Processor** | ARM64-v8a | Snapdragon 6 Gen 1+ |

## Database Specs

| Parameter | Value |
|-----------|-------|
| **Total Records** | ~1.78 Billion (178 Crore) |
| **Shard Count** | Dynamic `part_*.db` files (no fixed count) |
| **Total Size** | ~55 GB (ZSTD compressed) |
| **Per Shard** | ~7.4 Crore rows, ~2.3 GB |
| **Compression** | ZSTD (Zstandard) |
| **Search Index** | FTS5 Trigram tokenizer |
| **Encryption** | SQLCipher AES-256 |

## Getting Started

```bash
# 1. Clone the repo
git clone <repo-url>
cd fbi

# 2. Setup Rust toolchain for Android
rustup target add aarch64-linux-android

# 3. Build the Rust native library and place libdb_core.so in app/src/main/jniLibs/
#    Full commands: docs/REAL_DATA_SETUP.md

# 4. Open in Android Studio
# File → Open → select fbi/ folder (root build files are still required)

# 5. Put real shards on the SSD and configure filesDir/fbi_config.json
#    (see docs/REAL_DATA_SETUP.md), then Run
```

## Project Structure

```
fbi/
├── app/                    # Android App (Kotlin + Jetpack Compose)
├── rust-core/              # Rust Native Engine (libdb_core.so)
├── data/                   # Static assets (pincode geo, samples)
├── scripts/                # Build & data processing scripts
└── docs/                   # Documentation (you are here)
    ├── README.md
    ├── ARCHITECTURE.md
    ├── NEW_FEATURES.md     # 80+ features (merged from FEATURES.md)
    ├── TECH_STACK.md
    ├── DESIGN.md
    └── WORKFLOW.md
```

## License

Private & Confidential — Internal Use Only.

---

> **Note**: Yeh ek investigative tool hai. Iska responsible use karna user ki zimmedaari hai.