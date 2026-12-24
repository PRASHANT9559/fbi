# 🔧 Tech Stack — FBI Intelligence App

## Stack Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    PRESENTATION                             │
│  Kotlin • Jetpack Compose • Material 3                      │
├─────────────────────────────────────────────────────────────┤
│                    BUSINESS LOGIC                           │
│  Kotlin Coroutines • Flow • ViewModel • Hilt DI             │
├─────────────────────────────────────────────────────────────┤
│                     BRIDGE                                  │
│         JNI • UniFFI • JSON • Protobuf                      │
├─────────────────────────────────────────────────────────────┤
│                  NATIVE ENGINE (Rust)                       │
│  Rust • rusqlite • rayon • zstd • petgraph • ring           │
│  • strsim • symphononia • cpals • rodio • qrcode            │
├─────────────────────────────────────────────────────────────┤
│                   STORAGE                                   │
│  SQLite (FTS5) • SQLCipher • ZSTD • Room (local edits)      │
└─────────────────────────────────────────────────────────────┘
```

---

## Detailed Tech Stack

### 📱 Frontend — Android UI

| Technology | Version | Purpose |
|-----------|---------|---------|
| **Kotlin** | 2.0+ | Primary language |
| **Jetpack Compose** | 1.6+ | Declarative UI framework |
| **Material 3** | Latest | Design system (dark mode) |
| **Compose Navigation** | 2.7+ | Screen navigation |
| **Compose Canvas** | Built-in | Graph rendering (force-directed) |
| **Hilt** | 2.51+ | Dependency injection |
| **Kotlin Coroutines** | 1.8+ | Async operations |
| **Kotlin Flow** | Built-in | Reactive data streams |
| **Compose MultiWindow** | 1.6+ | Split-screen for case boards |
| **Coil** | 2.6+ | Image loading (photos in profiles) |

### ⚙️ Backend — Rust Native Engine

| Crate | Version | Purpose |
|-------|---------|---------|
| **rusqlite** | 0.31+ | SQLite bindings (bundled with FTS5) |
| **rayon** | 1.10+ | Parallel iterator (multi-shard search) |
| **zstd** | 0.13+ | ZSTD compression/decompression |
| **serde** / **serde_json** | 1.0+ | JSON serialization |
| **jni** | 0.21+ | Java Native Interface bindings |
| **r2d2** | 0.8+ | Connection pooling |
| **ring** | 0.17+ | AES-256 encryption |
| **strsim** | 0.11+ | String similarity (Levenshtein, Jaro-Winkler) |
| **petgraph** | 0.6+ | Graph data structures (BFS, centrality, Louvain) |
| **unicode-segmentation** | 1.11+ | Hindi text handling |
| **anyhow** / **thiserror** | 1.0+ | Error handling |
| **log** / **android_logger** | 0.4+ | Logging |
| **chrono** | 0.4+ | Date/time handling (temporal graph) |
| **uuid** | 1.9+ | Unique IDs (cases, watchlist entries) |
| **qrcode** | 0.12+ | QR code generation (encrypted share) |
| **image** | 0.25+ | Image processing (graph screenshot, face) |
| **rodio** | 0.17+ | Audio playback (voice notes) |
| **cpal** | 0.15+ | Audio capture (voice-to-text field notes) |
| **symphononia** | 0.7+ | Opus audio codec (voice notes compression) |
| **winterfell** | 0.1+ | STARK proofs (optional: audit trail integrity) |
| **csv** | 1.3+ | CDR/bulk import parsing |
| **calamine** | 0.10+ | Excel (.xlsx) import |
| **quick-xml** | 0.31+ | VCF/vCard import parsing |

### 🔗 Bridge — Kotlin ↔ Rust

| Option | Pros | Cons | Choice |
|--------|------|------|--------|
| **Raw JNI** (`jni` crate) | No extra dependency, full control | Boilerplate, manual type mapping | ✅ Phase 1 |
| **UniFFI** (Mozilla) | Auto-generates Kotlin bindings from Rust | Extra build step, larger binary | 🔄 Phase 2+ |
| **Protobuf** | Efficient binary serialization for graph data | Schema management overhead | ✅ Phase 3+ |

### 💾 Database & Storage

| Technology | Purpose |
|-----------|---------|
| **SQLite 3.45+** | Core database (bundled in rusqlite) |
| **FTS5 Trigram** | Full-text search with partial matching |
| **ZSTD** | Blob compression (zstd_payload column) |
| **SQLCipher** | AES-256 database encryption |
| **Android Keystore** | Secure key storage for encryption keys |
| **Room** | Local edits, watchlist, cases, audit log (app-private) |
| **EncryptedSharedPreferences** | Settings, decoy PIN, self-destruct config |

### 🗺️ Mapping & Geo

| Technology | Purpose |
|-----------|---------|
| **osmdroid** | Offline map tiles rendering |
| **Custom Pincode JSON** | 19,000 pincodes → lat/lng mapping (~2 MB) |
| **GeoJSON** | Geofence polygon definitions |

### 📷 OCR & ML

| Technology | Purpose |
|-----------|---------|
| **Google ML Kit** (Offline) | Text recognition from camera (OCR) |
| **Google ML Kit** (Offline) | Face detection + face embeddings |
| **CameraX** | Camera API for OCR scanner & face capture |
| **tflite** (optional) | On-device GNN for predictive link analysis |
| **Android Speech** | Voice-to-text for field notes |

### 📶 P2P & Networking

| Technology | Purpose |
|-----------|---------|
| **WifiP2pManager** | WiFi Direct multi-user sync (no internet) |
| **Network Service Discovery (NSD)** | Peer discovery for team sync |
| **CRDT** (custom Rust impl) | Conflict-free replicated data types for case boards |
| **AES-256-GCM** | Encrypted P2P traffic |

### 📄 Export & Reports

| Technology | Purpose |
|-----------|---------|
| **iText 7** | PDF dossier generation |
| **MPAndroidChart** | Dashboard charts & statistics |
| **Compose Canvas** | Graph image export (screenshot/share) |

### 🛠️ Build & Tooling

| Tool | Purpose |
|------|---------|
| **Gradle 8.5+** | Android build system |
| **Cargo** | Rust build system |
| **Android NDK r26+** | Native library compilation |
| **cross** (Rust) | Cross-compilation helper for ARM64 |
| **cargo-ndk** | Easy Rust → Android builds |
| **Android Studio Koala+** | IDE |
| **Git** | Version control |

---

## Rust Cargo.toml (Updated)

```toml
[package]
name = "db_core"
version = "0.2.0"  # Bumped for new features
edition = "2021"

[lib]
name = "db_core"
crate-type = ["cdylib"]  # Shared library for Android

[dependencies]
# Database
rusqlite = { version = "0.31", features = ["bundled", "fts5"] }
r2d2 = "0.8"
r2d2_sqlite = "0.24"

# Compression
zstd = "0.13"

# Parallelism
rayon = "1.10"

# Serialization
serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"

# JNI Bridge
jni = { version = "0.21", features = ["invocation"] }

# Graph
petgraph = "0.6"

# String matching
strsim = "0.11"
unicode-segmentation = "1.11"

# Encryption
ring = "0.17"

# Error handling
anyhow = "1.0"
thiserror = "1.0"

# Logging
log = "0.4"
android_logger = "0.13"

# Date/time (temporal graph, SIM swap timeline)
chrono = "0.4"

# Unique IDs (cases, watchlist, audit log)
uuid = { version = "1.9", features = ["v4"] }

# QR code (encrypted share)
qrcode = "0.12"

# Image processing (graph screenshot, face recognition)
image = "0.25"

# Audio (voice-to-text field notes)
cpal = "0.15"
rodio = "0.17"
symphononia = "0.7"

# Import/Export
csv = "1.3"
calamine = "0.10"
quick-xml = "0.31"

# Audit trail integrity (optional)
winterfell = "0.1"

# ML / GNN (offline predictive links)
# tch = "0.13"  # LibTorch bindings — optional for GNN
# ndarray = "0.15"  # For ML math
```

---

## Kotlin Gradle Dependencies (Updated)

```kotlin
// app/build.gradle.kts

dependencies {
    // Compose BOM
    implementation(platform("androidx.compose:compose-bom:2024.06.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.foundation:foundation")

    // Navigation
    implementation("androidx.navigation:navigation-compose:2.8.0")

    // ViewModel + Lifecycle
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.0")

    // Hilt DI
    implementation("com.google.dagger:hilt-android:2.51")
    kapt("com.google.dagger:hilt-compiler:2.51")
    implementation("androidx.hilt:hilt-navigation-compose:1.2.0")

    // Biometric
    implementation("androidx.biometric:biometric:1.2.0-alpha05")

    // Encrypted preferences
    implementation("androidx.security:security-crypto:1.1.0-alpha06")

    // Room (local edits, watchlist, cases, audit log)
    implementation("androidx.room:room-runtime:2.6.1")
    kapt("androidx.room:room-compiler:2.6.1")
    implementation("androidx.room:room-ktx:2.6.1")

    // CameraX (OCR + face capture)
    implementation("androidx.camera:camera-camera2:1.3.4")
    implementation("androidx.camera:camera-lifecycle:1.3.4")
    implementation("androidx.camera:camera-view:1.3.4")

    // ML Kit OCR (Offline)
    implementation("com.google.mlkit:text-recognition:16.0.0")

    // ML Kit Face Detection (Offline)
    implementation("com.google.mlkit:face-detection:16.2.0")

    // Map (Offline)
    implementation("org.osmdroid:osmdroid-android:6.1.18")

    // Charts (dashboard)
    implementation("com.github.PhilJay:MPAndroidChart:v3.1.0")

    // PDF Export
    implementation("com.itextpdf:itext7-core:7.2.5")

    // Image loading
    implementation("io.coil-kt:coil-compose:2.6.0")

    // Voice / Audio
    implementation("androidx.media:media:1.7.0")

    // WiFi Direct (P2P sync)
    // Uses android.net.wifi.p2p (Android framework API)
}
```

---

## Build Pipeline

```
Source Code
    │
    ├── Rust (cargo ndk build --target aarch64-linux-android --release)
    │       │
    │       └── Output: libdb_core.so
    │               │
    │               └── Copy to: app/src/main/jniLibs/arm64-v8a/
    │
    └── Kotlin (gradle assembleRelease)
            │
            └── Output: fbi-release.apk
                    │
                    └── Contains: libdb_core.so + Kotlin code + Resources
```

---

## Performance Targets (Updated)

| Metric | Target | Method |
|--------|--------|--------|
| Search latency | <15ms (exact), <50ms (fuzzy) | rayon parallel + FTS5 |
| Batch search (100 numbers) | <2 seconds | Parallel shard queries |
| Graph generation (3 hops) | <100ms | BFS + visited set |
| Community detection (Louvain) | <500ms | petgraph + Louvain |
| Temporal graph render | <200ms | Chrono + canvas |
| ZSTD decompress (per record) | <0.5ms | Streaming decompress |
| App cold start | <2 seconds | Lazy shard loading |
| Memory usage | <250 MB peak | Native memory, not JVM heap |
| UI frame rate | 60 FPS constant | Compose + off-main-thread Rust |
| APK size | <35 MB | Rust .so ~10MB + Kotlin ~18MB |
| Voice-to-text latency | <800ms | ML Kit on-device |
| Face match | <1s | ML Kit face detection + embedding |
| P2P sync (case board) | <1s per change | WiFi Direct + CRDT |
| QR generate (encrypted) | <100ms | AES-256 + qrcode crate |