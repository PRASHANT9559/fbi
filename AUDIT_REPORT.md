# Flutter Application — Red Team, Functional & Crash Forensics Audit Report

**Project:** `fbi_intel` — "FBI — Field-Based Intelligence App" (Flutter client + Rust native engine)
**Audit mode:** AEGIS-UNIVERSAL A+B (security, functional/business logic, crash forensics, static-only)
**Report file:** `AUDIT_REPORT.md` (repository root)

---

## 1. Audit metadata

- **Project and repository revision:** `/mnt/sdcard/download/project/fbi`. **Not a git repository** — `git rev-parse HEAD` / `git status` unavailable; no revision hash, no dirty-state baseline exists. `pubspec.yaml` version `1.0.0+1`; `rust-core/Cargo.toml` version `0.2.0`.
- **Audit date:** 2026-12-22.
- **Category and classification evidence:** Offline-first investigative / OSINT intelligence tool handling sensitive personal data. Evidence: `pubspec.yaml:2` ("Field-Based Intelligence App"), `README_FLUTTER.md:6-14` (truth rules; real SQLite shards; on-device scanning), `database/schema/*.sql` (PII/identity/relationship/finance/geolocation tables), `rust-core/src/ffi.rs` (search/record/graph engine C ABI), `lib/data/online/*` (opt-in online enrichment).
- **Detected and tested platforms:** Detected — Android (`android/`), iOS (`ios/`), web (`web/`, stub engine only), Windows (`windows/`), Linux desktop implied by `rust_bridge_ffi.dart:61-62` (no `linux/` folder exists). **Tested at runtime: none** (policy-blocked, see §5).
- **Tool versions and environment:** Termux/Android phone environment. `flutter`, `dart`, `cargo`/Gradle, `adb`, SQLite and package managers were **not executed** (repository policy + audit prompt §Precedence). Only read-only `find`/`grep`/file reads were used.
- **Authorization, scope and constraints:** Repository-wide read-only defensive audit of first-party files under `lib/`, `rust-core/`, `android/`, `ios/`, `web/`, `windows/`, `database/`, `scripts/`, `test/`, `docs/`, `assets/` and root docs. No source file modified. Only deliverable created: this report.
- **Repository policy constraints enforced:** Per the audit protocol's NextGen/Termux rule: no `flutter`/`dart`/Gradle/`npm`/`pub get`/SQL/network/download/install commands. All build/test/analyzer/runtime checks are recorded as **BLOCKED** (§5, §14).

---

## 2. Executive summary

- **Confirmed distinct findings by severity and evidence status:**

  | Severity | Count | IDs |
  |---|---:|---|
  | High | 1 | SEC-001 |
  | Medium | 4 | SEC-002, SEC-003, BUG-001, BUILD-001 |
  | Low | 6 | SEC-004, BUG-002, BUILD-002, BUILD-003, UX-001, PERF-001 |
  | Info | 3 | INFO-001, INFO-002, INFO-003 |
  | **Confirmed total** | **11** | (Info observations reported separately) |

  Evidence status of the 11 confirmed findings: **PROVEN_BY_CODE = 6** (SEC-001, SEC-002, BUG-001, BUG-002, UX-001, PERF-001); **VERIFIED_CONFIGURATION = 5** (SEC-003, SEC-004, BUILD-001, BUILD-002, BUILD-003); **REPRODUCED = 0** (runtime execution blocked on this device).

- **Reproduced crashes vs code-proven uncaught failures:** **0 reproduced** (no runtime execution possible/allowed), **0 code-proven uncaught failures**. Every static crash candidate inspected (null asserts, `.first`/`[0]`, casts, `late` fields, timers/controllers, FFI boundary) was guarded or disposed correctly. See §8.
- **Other runtime errors, build failures and test failures:** None observed (all checks BLOCKED — not executed); no claim of pass/fail is made.
- **Most important confirmed risks:**
  1. **SEC-001 (High)** — The app-lock gate accepts two hard-coded universal PINs (`1234` unlocks; `0000` is the "decoy" PIN) embedded in the APK, with no per-install secret and no attempt limit. The lock is the only in-app control protecting real dossier data from anyone holding the unlocked device.
  2. **SEC-002 / BUG-001 (Medium)** — The app never re-locks on background/resume (session lasts for process lifetime), and the "stealth/decoy" PIN routes to the **same real dataset** as normal unlock — there is no decoy dataset. Under coercion the decoy reveals real intelligence.
  3. **SEC-003 (Medium)** — `android:allowBackup` is not disabled in the main manifest, so Android default auto-backup can copy `fbi_local.db` (family relations, crypto wallets, consent/audit rows, online cache with subject PII), plaintext photo attachments and local metadata to cloud backup. **BUILD-001 (Medium)** — release builds are signed with the debug keystore.
- **Assessment limitations:** Static review only. No analyzer, compiler, unit test, FFI execution or device/runtime reproduction was permitted on this phone. `pubspec.lock` / `Cargo.lock` are absent, so resolved dependency versions and advisories could not be verified. 76 of 111 `lib/` Dart files and 7 of 13 Rust sources received pattern-level prescan only (coverage ledger §4). The codebase is notably defensive: parameterized SQL, constant-time MAC checks, `Random.secure`, `flutter_secure_storage`, opt-in online mode, mounted guards, and honest "unavailable" stubs — findings are correspondingly few and calibrated.

---

## 3. Project fingerprint and architecture

### 3.1 Fingerprint

| Field | Value | Evidence |
|---|---|---|
| Project types | `offline_utility` (hybrid), `education`-adjacent PII registry? — **no**; primary: **investigative/OSINT desktop-class tool** → M8 local-first + M10 personal data + M4 fintech subset + M3 digital-footprint subset + M9 consumed public APIs | `lib/app.dart:22-108` (routes), `database/schema/*.sql` |
| Stack | Flutter/Dart (SDK `^3.10.0`), Rust (cdylib via `dart:ffi`), SQLite (sqflite local DB + 24 shard DBs via rusqlite), SQL schema files, Python maintenance scripts | `pubspec.yaml:6-64`, `rust-core/Cargo.toml`, `lib/data/offline/rust_bridge_ffi.dart` |
| Entry points | `lib/main.dart:11-18` (`main`), `lib/app.dart:119-130` (`FbiApp`, initial `Route.lock`), `rust-core/src/ffi.rs` (C ABI exports), `rust-core/src/lib.rs` (legacy JNI exports) | files |
| Trust boundaries | (1) app ↔ local SQLite / app-support files; (2) Dart ↔ Rust FFI (`libdb_core.so`); (3) user/operator ↔ lock gate (PIN/biometric); (4) app ↔ third-party public APIs when opt-in online mode is enabled; (5) QR payloads ↔ shard writes; (6) shard files ↔ Rust engine (ZSTD payloads) | `lib/main.dart`, `rust_bridge_ffi.dart`, `draft_store.dart`, `online_client.dart`, `qr_payload.dart` |
| Crown jewels | 24 SQLite shards with PII (Aadhaar/PAN/mobile/relations/finance/geo); local `fbi_local.db` (family relations, crypto wallets, consent/export audit, online cache); encrypted OCR/voice drafts; photo attachments; stored third-party API keys; operator PIN/access gate | `database/database_schema.sql`, `local_database.dart:106-266`, `api_key_store.dart`, `attachment_store.dart` |
| Platforms | android, ios, web (stub engine), windows, linux (implied) | `lib/data/offline/rust_bridge_ffi.dart:61-71`, `rust_bridge.dart:4` |
| Not provided | Real 24-shard SQLite databases, `fbi_config.json`, `pubspec.lock`, `Cargo.lock`, backend/server (none exists by design), crash logs / logcat / stack traces, build artifacts | repo listing |

### 3.2 Verified layers and data flows

- **Startup (`lib/main.dart:37-60`):** `LocalDatabase.init()` opens `fbi_local.db` (sqflite, version 1, `busy_timeout`, `foreign_keys=ON`) and creates/seed tables; then `FbiRepository.shardPath()` reads `<app support>/fbi_config.json` for `ssd_path`; `FbiRepository.configure(path)` calls synchronous FFI `fbi_init_engine`, which opens all 24 shard files `part_01.db..part_24.db` with rusqlite and PRAGMA settings (`rust-core/src/database.rs:89-122`). Failure → explicit `DATA UNAVAILABLE` status line, never a guessed path.
- **Engine facade (`lib/data/offline/fbi_repository.dart`):** every call returns `RepoSuccess`/`RepoFailure`/`RepoNotReady`; JSON is validated; engine `error`/`available:false` maps to failure.
- **FFI (`lib/data/offline/rust_bridge_ffi.dart`):** loads `libdb_core.so`/`.dll`/`.dylib` (iOS: process symbols); the exported C ABI in `ffi.rs` (45 `#[no_mangle]` exports: 33 direct declarations + 12 generated by the `unavailable_json*!` macros); errors returned as explicit JSON; strings freed via `fbi_free_string`; `_requireReady()` throws `StateError` if uninitialised (repository checks `ready()` first).
- **Rust engine:** real search (`search_engine.rs` — exact mobile lookup, quoted/escaped FTS5 trigram, Jaro-Winkler fuzzy), graph (`graph_resolver.rs`), record read/save (`database.rs`), ZSTD payload codec. Modules without a real source return `unavailable` JSON honestly (`ffi.rs:201-342`); `SecurityEngine` states no root/Frida/Play Integrity detector is connected (`security_engine.rs:28-37`).
- **Local persistence:** `fbi_local.db` holds family relationships, governance/extension CRUD tables, crypto wallets/txns, `pincode_cache`, `online_enrichment_cache`, `encrypted_drafts` (ciphertext), `record_attachments` (metadata). Drafts encrypted with AES-256-CBC + HMAC-SHA256, MAC verified before decrypt, keys from `Random.secure` in Keystore-backed secure storage (`draft_store.dart:35-49, 61-76, 138-152`). Attachments re-encoded JPEG + SHA-256, stored under app support `attachments/` (`attachment_store.dart:43-100`).
- **Online layer (disabled by default):** `OnlineModeService.isEnabled()` reads `shared_preferences` key `online_enrichment_enabled` default `false` (`online_client.dart:236-239`); HTTPS `http` client with 10 s timeout; source-labelled SQLite cache (`online_client.dart:35-57, 90-170`). Pincode lookup uses `https://api.postalpincode.in` (`pincode_service.dart:128`). API keys in `flutter_secure_storage` with `AndroidOptions(encryptedSharedPreferences: true)` (`api_key_store.dart:11-44`).
- **Access gate:** initial screen `Route.lock` (`app.dart:130`) → `LockScreen` keypad/biometric (`app.dart:145-169, 274-279`); `local_auth.authenticate(biometricOnly: true)`. No lifecycle re-lock exists (grep `AppLifecycleState|WidgetsBindingObserver`: 0 matches in `lib/`).
- **Truth-rule UI:** party screens are real-data screens; `DemoDataBanner` (`fbi_theme.dart:777-804`, text "DEMO DATA — NOT REAL INTELLIGENCE") is injected for every route **not** in the allow-list at `app.dart:178-205` (printed at `app.dart:259-260`).
- **Ambiguous / unused:** `database/schema/24_access_control.sql` RBAC tables are only seeded into the generic schema-extension CRUD UI (`models/schema_extensions.dart:180-218`, `extension_repository.dart:84-97`); no runtime authorization check consumes them (INFO-002).

### 3.3 Architecture diagram (grounded in code)

```mermaid
flowchart TD
  U[Operator] --> L["LockScreen (hard-coded PIN 1234/0000; biometric via local_auth) — app.dart:274"]
  L --> APP["FbiApp route switch — app.dart:270"]
  APP --> S["Search / Profile / Graph / OCR / QR / Settings / Hubs"]
  S --> REPO["FbiRepository (JSON parse, RepoResult) — fbi_repository.dart"]
  S --> SCRDB["LocalDatabase fbi_local.db (sqflite): relations, governance, crypto, cache, drafts, attachments"]
  S --> DS["DraftStore AES-256-CBC+HMAC; key in flutter_secure_storage — draft_store.dart"]
  S --> ATT["AttachmentStore JPEG+SHA-256 in app support — attachment_store.dart"]
  S --> ON["OnlineModeService (default OFF) → HTTPS public APIs → SQLite cache — online_client.dart"]
  S --> KEY["ApiKeyStore (flutter_secure_storage) — api_key_store.dart"]
  REPO --> FFI["RustBridge dart:ffi — rust_bridge_ffi.dart"]
  FFI --> RUST["libdb_core.so — ffi.rs / search_engine.rs / database.rs / graph_resolver.rs"]
  RUST --> SH["24 SQLite shards part_01..24.db (explicit ssd_path from fbi_config.json)"]
  RUST --> Z["ZSTD payload codec"]
  S --> QR["QrPayload SHA-256 envelope → shard write after confirm — qr_payload.dart"]
```

---

## 4. Audit coverage ledger

Enumerated under `lib/ rust-core/ android/ ios/ web/ windows/ database/ scripts/ test/ docs/ assets/`: **291 files** (first-party; includes assets/binaries). Plus 13 root docs/config files. No file was modified. "Prescan-only" = covered by deterministic grep prescan (Part 3 patterns) and file-level inspection, not line-by-line review.

| Module / file or path group | Enumerated files | Reviewed | Partial / blocked | Exclusions and reasons |
|---|---:|---:|---|---|
| `lib/` root (`main.dart`, `app.dart`) | 2 | 2 | 0 | — |
| `lib/core/` (`config.dart`, `result.dart`) | 2 | 2 | 0 | — |
| `lib/theme/` (`fbi_theme.dart`, `app_icons.dart`) | 2 | 0 | 1 partial (`fbi_theme.dart:545-624, 775-804`) | `app_icons.dart` prescan-only |
| `lib/models/` | 13 | 0 | 1 partial (`governance.dart:125-184`) | 12 prescan-only |
| `lib/data/offline/` | 19 | 8 (`rust_bridge`, `rust_bridge_ffi`, `rust_bridge_stub`, `fbi_repository`, `local_database`, `draft_store`, `qr_payload`, `attachment_store`) | 2 partial (`governance_repository`, `cdr_csv_importer`) | 9 prescan-only (`index`, `crypto_repository`, `dossier_pdf`, `duplicate_guard`, `extension_repository`, `family_repository`, `indian_validators`, `ocr_record_mapper`, `scan_handoff`) |
| `lib/data/online/` | 12 | 2 (`api_key_store`, `online_client`) | 3 partial (`pincode_service`, `geocoding_service`, `crypto_explorer_service`) | 7 prescan-only (`ifsc`, `network_intel`, `breach`, `username_osint`, `profile_enrichment`, `provider_catalog`, `index`) |
| `lib/screens/` | 61 | 2 (`lock_screen`, `self_destruct_screen`) | 12 partial (`profile_screen` 1-839, `steganography`, `tamper_detection`, `settings`, `predictive_link`, `sim_swap`, `map`, `qr_scan`, `live_ocr`, `ocr_scan`, `reverse_search`, `online_osint_hub`) | 47 prescan-only (demo screens, hubs, placeholder screens) |
| **`lib/` total** | **111** | **16** | **19** | **76 prescan-only** |
| `rust-core/src/` + `Cargo.toml` | 13 `.rs` + manifest | 4 full (`ffi.rs`, `search_engine.rs`, `security_engine.rs`, `zstd_codec.rs`) + `Cargo.toml` | 2 partial (`lib.rs:1-85`, `database.rs:85-284,715-733`) | 7 prescan-only (`graph_resolver`, `anomaly_detector`, `predictive_links`, `cdr_analyzer`, `financial_engine`, `p2p_sync`, `watchlist`) |
| `android/` | 18 | 3 (`main/AndroidManifest.xml`, `app/build.gradle.kts`, `MainActivity.kt`) | 0 | 15 build/gradle/resource/launcher icon files prescan-only; debug/profile manifests not read |
| `ios/` | 36 | 1 (`Runner/Info.plist`) | 0 | 35 project/storyboard/asset files not reviewed |
| `web/` | 8 | 1 (`index.html`) | 0 | 7 icons/manifest/css prescan-only |
| `windows/` | 17 | 0 | 0 | 17 prescan-only (desktop runner, not reachable by reviewed logic) |
| `database/` | 31 `.sql` | 1 (`schema/24_access_control.sql`) | 1 partial (`database_schema.sql`) | 29 schema files prescan-only (grep for auth/password/token/PII patterns) |
| `scripts/` | 6 `.py` (+`requirements.txt`, 1 `.pyc`) | 0 | 0 | grep-only for dangerous patterns (`subprocess`, `eval`, secrets) — 0 hits |
| `test/` | 11 `.dart` | 0 | 0 | Existing test suite listed; not reviewed line-by-line; **not executed** (BLOCKED) |
| `docs/` | 20 `.md` | 2 (`docs/` index not read; `README_FLUTTER.md`, `SECURITY.md` at root read) | 0 | 18 architecture/ADR/audit docs prescan-only |
| `assets/` | 15 | 0 | 0 | Images/SVG/Lottie binary-or-generated; not reviewed |
| Root docs/config (13) | 13 | partial (`pubspec.yaml`, `analysis_options.yaml` not read beyond size, `SECURITY.md`, `README_FLUTTER.md`, `fbi_config.example.json`) | — | `fbi.md`, `SKILL.md`, `api_key.md`, `CHANGELOG.md`, `CONTRIBUTING.md`, `agent.md`, `universal_audit_prompt.md` not read (docs; `api_key.md` greped for key shapes — none) |

**Blocked/excluded sources of truth:** runtime databases (`part_01..24.db`, `fbi_local.db`), `fbi_config.json`, lockfiles, device logs, crash traces, compiled native library, actual platform builds.

---

## 5. Diagnostics and testing evidence

| Check | Exact command / method | Target | Exit code / observed result | Evidence / limitation |
|---|---|---|---|---|
| Git baseline | `git rev-parse HEAD` / `git status` (not executed; `.git` absent from directory listing) | repo root | Directory is **not a git repository** | No revision hash or dirty-state baseline exists |
| Repository inventory | read-only `find`, `ls`, `wc` | `lib/ rust-core/ android/ ios/ web/ windows/ database/ scripts/ test/ docs/ assets/` | 291 files enumerated; 111 Dart, 13 Rust | Used for §4 ledger |
| Prescan — secrets | `grep` pattern `(api[_-]?key|secret|token|passwd|password)\s*[:=]\s*['"]…` + known key shapes | `lib/`, `*.md` | **0 matches** | No hardcoded credentials/secrets found in first-party code/docs |
| Prescan — TLS/cleartext | `grep` `badCertificateCallback|allowInvalidCertificates|TrustAll`; `http://` in `*.dart` | `lib/` | **0 matches** in `lib/` (only self-reference in the audit prompt file) | All network URLs HTTPS; no certificate bypass |
| Prescan — logging | `grep` `print(|debugPrint` in `lib/` | `lib/` | **0 matches** | No debug logging of PII/tokens |
| Prescan — SQL | `grep` `rawQuery(|execute(|insert(|update(|delete(` in `lib/data`; `format!` in SQL in `rust-core/src` | data layer + Rust | All user values bound via `?`/`params!`; FTS query quoted/escaped; table names validated against const specs | Clean |
| Prescan — crash sites | `grep` `late`, `.first/.last/.single/firstWhere`, `int.parse/double.parse`, `as Type`, `!.`, `mounted`, `setState` | `lib/` | Every inspected candidate guarded (see §15) | No proven uncaught failure |
| Rust panic scan | `grep` `unwrap()/expect(/panic!/catch_unwind/unsafe/[0]` | `rust-core/src` | 1 `panic!` in `DatabaseManager::default` (no callers); 0 `catch_unwind`; 1 `unsafe` block in zeroize (plus FFI CStr) | `DatabaseManager::default` unreachable (0 call sites) |
| `flutter --version` / `dart --version` | not executed | toolchain | **BLOCKED** (NextGen/Termux policy: no flutter/dart commands on phone) | Requires authorized PC |
| `flutter analyze --no-pub` | not executed | whole app | **BLOCKED** | Requires authorized PC |
| `flutter test --no-pub` | not executed | 11 test files | **BLOCKED** | Requires authorized PC |
| `cargo build --release` / `cargo test` | not executed | `rust-core/` | **BLOCKED** (no cargo on phone / policy) | Requires authorized PC |
| SQLite schema validation / shard checks | not executed | `database/schema/*.sql`, shard DBs absent | **BLOCKED** | Shard files not provided |
| Runtime crash repro / `adb logcat` | not executed | device | **BLOCKED** — no crash log supplied; no device tooling | Static-only crash analysis (§8) |
| Dependency advisory check | not executed | `pubspec.yaml` (no lockfile), `Cargo.toml` (no lockfile) | **BLOCKED** — no network, no resolved versions | Versions unverified; no CVE claims made |

---

## 6. Confirmed findings summary

| ID | Severity | Status | Category | File:line | Affected workflow | Impact |
|---|---|---|---|---|---|---|
| SEC-001 | High | PROVEN_BY_CODE | Auth / local access control | `lib/screens/core/lock_screen.dart:39-42` | App unlock | Universal hard-coded PINs (`1234`/`0000`) in APK; no per-install secret, no lockout; gate protecting real dossiers trivially bypassed |
| SEC-002 | Medium | PROVEN_BY_CODE | Session lifecycle | `lib/app.dart:130` | App lock lifecycle | No re-lock on background/resume; one unlock lasts process lifetime |
| SEC-003 | Medium | VERIFIED_CONFIGURATION | Mobile storage / backup | `android/app/src/main/AndroidManifest.xml:2-5` | Android release build | Default `allowBackup=true` allows cloud backup extraction of `fbi_local.db`, plaintext attachments, cache |
| BUG-001 | Medium | PROVEN_BY_CODE | Functional / safety feature | `lib/app.dart:275-279` | Decoy unlock | "Decoy/stealth" PIN opens the real dataset; decoy mode does not exist |
| BUILD-001 | Medium | VERIFIED_CONFIGURATION | Release configuration | `android/app/build.gradle.kts:32-37` | Android release build | Release APK/AAB signed with the debug keystore |
| SEC-004 | Low | VERIFIED_CONFIGURATION | Secret hygiene docs | `SECURITY.md:13-19`, `lib/core/config.dart:3` | Repository handling | No `.gitignore` anywhere despite SECURITY.md/config comment claiming `.env`/`fbi_config.json` are ignored; `.env.example` absent |
| BUG-002 | Low | PROVEN_BY_CODE | Truth rule / security UX | `lib/screens/security/tamper_detection_screen.dart:27-73`; `self_destruct_screen.dart:61-63,146-151`; `steganography_screen.dart:89-95` | Security demo screens | Hard-coded "PASSED/ACTIVE/CLEAN/ARMED" verdicts and a code-free override button; mitigated by the visible DemoDataBanner |
| BUILD-002 | Low | VERIFIED_CONFIGURATION | Platform metadata / iOS | `ios/Runner/Info.plist:7-8,15-16,44-51`; `web/index.html:21,26,32` | iOS/web packaging | App identity left as template ("ToDo"/"todo_with_grab"); `NSFaceIDUsageDescription` missing while `local_auth(biometricOnly:true)` is used |
| BUILD-003 | Low | VERIFIED_CONFIGURATION | Build reproducibility | `pubspec.yaml:6-64`; `rust-core/Cargo.toml:1-21` | Build/supply chain | No `pubspec.lock` and no `Cargo.lock` committed; caret ranges resolve unpinned |
| UX-001 | Low | PROVEN_BY_CODE | Truth-rule labelling | `lib/app.dart:178-205,259-260`; `lib/screens/field/map_screen.dart:141-199` | Map screen | "DEMO DATA — NOT REAL INTELLIGENCE" banner shown over the real-data Map screen |
| PERF-001 | Low | PROVEN_BY_CODE | Reliability / responsiveness | `lib/main.dart:43-50`; `lib/data/offline/rust_bridge_ffi.dart:102-115,130-140` | Startup, search, dossier | Synchronous FFI (24-shard open, FTS across 24 shards, ZSTD) executed on the UI isolate; impact unmeasured |
| INFO-001 | Info | PROVEN_BY_CODE | Privacy / data at rest | `lib/data/online/online_client.dart:121-138` | Opt-in online enrichment | Third-party lookup payloads (subject queries + results) stored unencrypted in SQLite; egress only when operator enables online mode (default OFF) |
| INFO-002 | Info | PROVEN_BY_CODE | Authorization model | `database/schema/24_access_control.sql:5-100`; `lib/models/schema_extensions.dart:180-218` | Local RBAC | RBAC/policy tables exist but are only manual CRUD; no runtime authorization enforcement in client |
| INFO-003 | Info | PROVEN_BY_CODE | FFI hardening | `rust-core/src/ffi.rs:52-342` | Native bridge | No `catch_unwind` around `extern "C"` exports; currently no reachable panic found, but any future panic would abort the process |

---

## 7. Security and privacy findings

### [SEC-001] Hard-coded universal unlock PINs with no per-install secret or attempt limit
- **Severity:** High
- **Evidence status:** PROVEN_BY_CODE
- **Category / affected domain:** Authentication / local access control (MASVS-AUTH class; unverified mapping) — M8 offline/local-first, M10 personal data
- **Platform / build mode (if relevant):** All platforms; any build mode
- **Exact location:** `lib/screens/core/lock_screen.dart:39-42` (and module comment `:3-5`)
- **Affected symbols and call sites:** `_LockScreenState._handleDigit`; wired as the initial route gate at `lib/app.dart:130, 274-279`
- **Evidence:**
  ```
          if (next == '0000' && widget.onDecoyUnlock != null) {
            widget.onDecoyUnlock!();
          } else if (next == '1234' || next == '0000') {
            widget.onUnlock!();
  ```
  ```
  /// The demo PIN from the original client is preserved: 1234 unlocks, 0000 is
  /// the stealth/decoy PIN. Biometric unlock is wired by the app root through
  ```
- **Trace (security/business findings):** SOURCE: static string constants in `lock_screen.dart` (attacker obtains them from the shipped APK or source) → PATH: `LockScreen._handleDigit` compares the 4-digit entry against `'0000'` / `'1234'` on every press → SINK: `widget.onUnlock!()` / `widget.onDecoyUnlock!()` → `_go(Route.search)` in `app.dart:276,278` (full app access, real dossiers readable).
- **Expected behavior:** An access gate protecting the dossier database should authenticate against a per-install secret (stored as a salted hash in Keystore/Keychain) or biometrics, and throttle repeated failures.
- **Actual behavior:** Membership in two 4-digit constants unlocks every installation. Wrong entries only clear `_enteredPin` (`lock_screen.dart:43-46`); there is no counter, delay or lockout (0 matches for throttling in the widget). Task-affinity/OS lock screen is the only other barrier.
- **Preconditions and reachable execution path:** App relaunch → `FbiApp` state starts at `Screen(Route.lock)` (`app.dart:130`) → `LockScreen` keypad → entering `1234` or `0000` calls `_go(Route.search)`. Reachable with physical access to an unlocked device, or after process restart while device is unlocked.
- **Trigger:** Type `1234` (or `0000`) on the lock screen and the app opens to Search with the real engine data.
- **Root cause:** Demo PIN logic copied from the Kotlin client is the production gate; no enrollment/storage layer exists.
- **Impact and affected scope:** Read access to the full PII dossier set (24 shards), local relations/crypto/consent data, OCR drafts (if the separate draft key is present on device) and scan flows for anyone holding the device. Also defeats the intended "classify the device" posture.
- **Counterevidence checked:** Screen shows the `DemoDataBanner` (route `lock` is not in the allow-list at `app.dart:178-205`), and the header comment calls it a demo PIN. However the route is the real gate (`app.dart:130`, `:274-279`), not a demo screen; biometric (`local_auth`) is optional and requires an explicit tap; there is no server/OS-level compensating control in app code.
- **Verification method:** Direct source proof (`lock_screen.dart:39-46`, `app.dart:130,274-279`); no runtime execution.
- **Runtime verification outcome:** Not executed (BLE/policy: no run on this device).
- **Recommended correction:** On first launch, force the operator to enroll a per-install PIN/phrase; store only a slow hash (PBKDF2/Argon2) in `flutter_secure_storage`; delete the `'1234'`/`'0000'` constants; add exponential backoff / retry cap (with wipe-after-N policy if desired); keep biometrics as an alternative but never the sole factor. Remove the decoy path until a real decoy dataset exists (see BUG-001).
- **Regression test:** Fresh install → no hard-coded PIN accepted (1234/0000 rejected); correct enrolled PIN unlocks; N wrong attempts trigger delay/lockout; stored record contains no plaintext PIN.
- **Limitations / severity rationale:** High, not Critical: requires device access while the device is unlocked/restartable, but the app is explicitly a "CLASSIFIED" PII vault and this is its only in-app control, with a universal public secret.

### [SEC-002] No re-lock on background/resume — unlocked session persists for the process lifetime
- **Severity:** Medium
- **Evidence status:** PROVEN_BY_CODE
- **Category / affected domain:** Session lifecycle (MASVS-AUTH class; unverified mapping)
- **Platform / build mode (if relevant):** All platforms
- **Exact location:** `lib/app.dart:129-130` (`_FbiAppState._screen = const Screen(Route.lock)`) — no lifecycle observer/state handling anywhere in `lib/`
- **Affected symbols and call sites:** `_FbiAppState` (`build`, `_go`); `main.dart` root widget `_FbiRootState`
- **Evidence:**
  ```
  class _FbiAppState extends State<FbiApp> {
    Screen _screen = const Screen(Route.lock);
  ```
  Verified absence: grep `AppLifecycleState|WidgetsBindingObserver|didChangeAppLifecycleState|AppLifecycleListener` across `lib/**/*.dart` → **0 matches**.
- **Trace (security/business findings):** SOURCE: device user sends the app to background (recents/home/lock screen) → PATH: no `WidgetsBindingObserver.didChangeAppLifecycleState` handler resets `_screen` or overlays the lock → SINK: resuming shows whatever dossier/graph/profile screen was open, without re-authentication.
- **Expected behavior:** A vault app whose lock screen is the entry control should return to the lock on background/inactivity (at least when `paused`/`hidden`), especially with a static PIN (SEC-001).
- **Actual behavior:** `_screen` persists in memory; the only way to see the lock again is process termination. `Route.lock` is not re-used.
- **Preconditions and reachable execution path:** Unlock once → navigate to Search/Profile → press Home or lock the device → hand device to someone / app switcher snapshot is visible → resume → data still shown. Also relates to the missing `FLAG_SECURE` claim advertized on `tamper_detection_screen.dart` (never set in `MainActivity.kt:1-5` or manifest).
- **Trigger:** Unlock, open a dossier, background the app, resume it — no PIN/biometric prompt appears.
- **Root cause:** No `WidgetsBindingObserver`/`AppLifecycleListener` and no inactivity timer in the root state.
- **Impact and affected scope:** Any temporary device access (or shoulder-surf/recents preview) after the app was once unlocked exposes the open dossier and navigation into other real screens.
- **Counterevidence checked:** Android OS lock screen is outside the app and may still gate the device; however the app makes no requirement for that and the reviewer found no lifecycle handling. `Route.lock` is reachable only at state creation.
- **Verification method:** Source proof + whole-tree grep for lifecycle handlers.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Mix `WidgetsBindingObserver` into `_FbiAppState`; on `AppLifecycleState.paused`/`inactive` (configurable timeout) call `setState(() => _screen = const Screen(Route.lock))` and clear transient record state; optionally add `FLAG_SECURE` in `MainActivity` (screenshots/recents) to match the demo screen's promise.
- **Regression test:** Unlock → open dossier → simulate `AppLifecycleState.paused` then `resumed` → lock screen is shown; after unlock the app returns to a neutral screen, not the previously open dossier.
- **Limitations / severity rationale:** Medium: substantial local data exposure window on shared/borrowed devices; no remote exploit.

### [SEC-003] Android auto-backup is enabled by default and can copy the local intel store off-device
- **Severity:** Medium
- **Evidence status:** VERIFIED_CONFIGURATION
- **Category / affected domain:** Mobile platform / data-at-rest (M8, M10)
- **Platform / build mode (if relevant):** Android (all build types; default `android:allowBackup="true"` when the attribute is omitted; targetSdk = Flutter default ≥ 31)
- **Exact location:** `android/app/src/main/AndroidManifest.xml:2-5`
- **Affected symbols and call sites:** `<application>` element; no `android:allowBackup`, `android:fullBackupContent`, or `android:dataExtractionRules` attributes; no backup rules XML in `android/app/src/main/res/`
- **Evidence:**
  ```
      <application
          android:label="FBI Intelligence"
          android:name="${applicationName}"
          android:icon="@mipmap/ic_launcher">
  ```
- **Trace (security/business findings):** SOURCE: Android Backup Manager / Google cloud backup for apps with backup enabled (default) → PATH: copies app data directory contents (including `databases/fbi_local.db`, `files/` app-support attachments) → SINK: backup stored in user's cloud backup and restorable on another device.
- **Expected behavior:** For an investigative tool handling PII, backups should be disabled or tightly excluded (`allowBackup="false"` and/or `dataExtractionRules` excluding databases/files; `draft_store`/`local_database` data should not leave the device).
- **Actual behavior:** No backup exclusion exists. Root `android/` tree contains no `fullBackupContent`/`dataExtractionRules` XML.
- **Preconditions and reachable execution path:** Device backup enabled (standard Android/Google backup), app installed, data written (`fbi_local.db` seeded at first launch by `LocalDatabase.init()` in `main.dart:40`; attachments via Profile screen; `online_enrichment_cache` when online mode used). Then backup runs → data copied off-device.
- **Trigger:** Enable Android backup on device → allow backup pass → inspect/extract the app's backup dataset (e.g., via restore on another device).
- **Root cause:** Manifest does not opt out of platform backup, unlike apps with sensitive local datasets.
- **Impact and affected scope:** `fbi_local.db` holds family relations, `crypto_wallets`/`crypto_transactions` (subject financial identifiers), `consent_records`, `export_audit`, `pincode_cache`, `online_enrichment_cache` (query values + results), `encrypted_drafts` (ciphertext only; key stays in Keystore and is not backed up) and `record_attachments` (file paths/metadata — attachment JPEGs live in app support and are plaintext, so also included in the backup), i.e. subject PII and photos leave the device/are restorable elsewhere. Encrypted drafts remain protected by Keystore-bound key.
- **Counterevidence checked:** Android 12+ lets the user disable backup and requires device credentials; attachments are plaintext JPEGs; `android:allowBackup` absent ⇒ platform default `true` (verified attribute absence in manifest; debug/profile manifests only add `INTERNET`). No `android:debuggable` set.
- **Verification method:** Manifest configuration inspection (absence of exclusion attributes).
- **Runtime verification outcome:** Not executed (no Android tooling permitted).
- **Recommended correction:** Add `android:allowBackup="false"` to `<application>` (pair with `android:fullBackupContent="false"` / `android:dataExtractionRules` for API 31+ if a partial policy is chosen); consider encrypting attachment files at rest with the DraftStore key.
- **Regression test:** `aapt2 dump xmltree`/manifest check shows `allowBackup=false`; `adb shell bmgr backupnow com.fbi.intel` produces "not eligible" (on an authorized test device).
- **Limitations / severity rationale:** Medium: requires backup to be enabled and access to the backup account, but it directly moves crown-jewel PII (plaintext DB and photos) off the device, contradicting the air-gapped design.

### [SEC-004] No `.gitignore` in the repository despite documentation claiming `.env` / `fbi_config.json` are ignored
- **Severity:** Low
- **Evidence status:** VERIFIED_CONFIGURATION
- **Category / affected domain:** Secret hygiene / repository configuration
- **Platform / build mode (if relevant):** Repository-root, any platform
- **Exact location:** `SECURITY.md:13-19`; `lib/core/config.dart:3` (claims); repository root listing (no `.gitignore`, no `.env.example`)
- **Affected symbols and call sites:** Repository packaging; `FbiConfig` config file `fbi_config.json` (`lib/core/config.dart:17,26`)
- **Evidence:**
  ```
- **Never commit** API keys, PINs, keystore material, shard files or
  `fbi_config.json`.
  - Third-party keys go into Android Keystore / iOS Keychain through
    `flutter_secure_storage` only (`lib/data/online/api_key_store.dart`).
  ```
  ```
- `.env` and real config files are gitignored; `.env.example` documents the
  contract without values.
  ```
  Root listing: no hidden files (`find . -maxdepth 3 -name ".*"` → none); the directory is not a git repository.
- **Trace (security/business findings):** SOURCE: developer using the repo → PATH: `git add .` with no ignore rules → SINK: `fbi_config.json` (shard path), keystore material, `.env`, real API keys could be committed/shared later.
- **Expected behavior:** `.gitignore` should exclude `.env*` (except example), `fbi_config.json`, keystores and local build artifacts, and `.env.example` should exist as documented.
- **Actual behavior:** Neither `.gitignore` nor `.env.example` exists; directory was distributed without them. (Currently no secrets are present in the tree — grep check found none.)
- **Preconditions and reachable execution path:** Repo initialized/committed/shared by a developer.
- **Trigger:** `git init && git add . && git commit` in this folder after creating local `fbi_config.json`/`.env`/keystore.
- **Root cause:** Missing ignore file; documentation asserts a control that is not implemented.
- **Impact and affected scope:** Potential future disclosure of config paths/credentials; no immediate disclosure found.
- **Counterevidence checked:** No secrets found in current files by prescan; the folder is not under git today.
- **Verification method:** Root directory inspection + documentation comparison.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Add `.gitignore` covering `.env*` (with `!.env.example`), `fbi_config.json`, `*.jks`/`*.keystore`, `key.properties`, build dirs; add `.env.example` documenting the contract; align SECURITY.md wording.
- **Regression test:** `git check-ignore -v fbi_config.json .env` returns a rule; attempting to stage them is blocked.
- **Limitations / severity rationale:** Low: prospective risk only; no current leak.

---

## 8. Crash and runtime failure forensics

**No crash was reproduced (runtime execution was not performed/allowed), and no code-proven uncaught failure was found in the reviewed scope.**

- **Event classification:** N/A — none confirmed.
- **Reproduced crashes:** 0. No `flutter run`/`adb logcat -b crash`/Crashlytics log was supplied or could be produced on this device.
- **Code-proven uncaught failures:** 0. Every static candidate was verified guarded before rejection (see §15 for the rejected list):
  - `capture.barcodes.first` (`qr_scan_screen.dart:53-55` guarded by `isEmpty`), `cleaned.first` (`cdr_csv_importer.dart:93-102` guarded by `length < 2`), `matches.first` (`ocr_scan_screen.dart:518-526` guarded by `isNotEmpty`), `decoded.first`/`results.first` (`pincode_service.dart:149-152`, `geocoding_service.dart:140-143,193-196`, `username_osint_service.dart:310-319`, `network_intel_service.dart:327-328` all type/empty-checked), `_graph!.nodes.first` (`graph_screen.dart:172` guarded by `isEmpty ?? true`).
  - Null-assert sites are all behind non-null guards (`_error!`, `_notice!`, `pin.primary!`, `report.*!`, `extensionDomainById(...)!` over const model ids) or inside `try/catch` (`draft_store.dart:136,141-143`).
  - External JSON casts in `crypto_explorer_service.dart` (lines 755, 813-837, 885-887, 901-902, 956-959) and `online_intel.dart` are guarded by `is Map`/`is List`/`isNotEmpty` checks; parser entry points wrap `FormatException` into `RepoFailure` (`geocoding_service.dart:123-129`, `pincode_service.dart:130-143`).
  - `late` fields (`crypto_screen`, `ner_screen`, `case_board`, `data_governance`, `family`, `schema_*`, `profile_screen`, `fbi_theme`) are assigned in initializers or `initState` before `build`; grep found no read-before-write path.
  - Controllers/timers/subscriptions: `_pincodeTimer?.cancel()` + controller disposal (`profile_screen.dart:775-783`), `live_ocr_screen.dart:111-127,196-202` (timer cancel + reader dispose), `qr_scan_screen.dart:45-49` (`_controller.dispose()`), `fbi_theme.dart:560-564, 625-631` (`AnimationController.dispose`); grep found no undisposed `TextEditingController`/`Timer` in reviewed screens.
  - `setState`/`BuildContext` after `await`: reviewed async methods carry `if (!mounted) return;` before `setState`/`Navigator`/`ScaffoldMessenger` (e.g., `profile_screen.dart:108,161,186,240,267,803,832`; `ocr_scan_screen.dart:496,524,538`; `live_ocr_screen.dart:140,153`), and `main.dart:58` guards its async init.
- **Rust/FFI boundary:** No reachable panic found in the reviewed call paths. `fbi_*` exports validate null pointers, return error JSON instead of panicking, and `with_db` handles a poisoned mutex (`lib.rs:42-51`). `DatabaseManager::open_shards` enforces 24 shards or returns error (`database.rs:89-114`), so `(hash as usize) % self.shards.len()` (`database.rs:600`) cannot divide by zero in an initialized engine. `DatabaseManager::default` panics by design (`database.rs:728-732`) but has **0 call sites**. Remaining hardening gap is tracked as INFO-003 (no `catch_unwind` on the C ABI).
- **Suggested hardening (not a confirmed crash):** Wrap each `extern "C"` export body in `std::panic::catch_unwind` and convert panics to error JSON so a Rust panic cannot abort the Flutter process; see INFO-003.
- **Environment limitations:** No device, no OS/Flutter version capture, no build artifacts, no timings.

---

## 9. Functional, business-logic and data findings

### [BUG-001] "Decoy/stealth" PIN opens the real dataset — decoy mode does not exist
- **Severity:** Medium
- **Evidence status:** PROVEN_BY_CODE
- **Category / affected domain:** Functional / personal-safety feature (M8/M10) — Unclassified CWE
- **Platform / build mode (if relevant):** All platforms
- **Exact location:** `lib/app.dart:274-279`; source of the claim: `lib/screens/core/lock_screen.dart:3-4,39-42`
- **Affected symbols and call sites:** `_FbiAppState._buildScreen` → `LockScreen(onUnlock:…, onDecoyUnlock:…)`
- **Evidence:**
  ```
        return LockScreen(
          onUnlock: () => _go(Route.search),
          onFingerprint: () => _authenticate(context),
          onDecoyUnlock: () => _go(Route.search),
        );
  ```
  ```
  /// The demo PIN from the original client is preserved: 1234 unlocks, 0000 is
  /// the stealth/decoy PIN.
  ```
- **Trace (security/business findings):** SOURCE: operator under coercion enters the documented decoy PIN `0000` → PATH: `_handleDigit` calls `widget.onDecoyUnlock!()` → `_go(Route.search)` (identical to normal unlock) → SINK: the real Search screen with real shard data is displayed.
- **Expected behavior:** A "stealth/decoy" PIN should open a harmless decoy dataset/UI (and hide that a hidden mode exists), exactly as the lock-screen comment and `log_screen.dart` design state; the real vault should remain locked.
- **Actual behavior:** Both callbacks navigate to `Route.search`; a grep of `lib/` finds no decoy dataset, decoy flag, or alternate repository anywhere. `0000` also matches the second branch `next == '1234' || next == '0000'` when `onDecoyUnlock` is null, so it always unlocks.
- **Preconditions and reachable execution path:** Lock screen displayed (startup or future re-lock) → enter `0000`.
- **Trigger:** At the lock screen type `0000` — the app opens the real Search screen.
- **Root cause:** Decoy callback wired to the normal unlock destination; no decoy data source implemented.
- **Impact and affected scope:** The only anti-coercion feature advertised by the UI is non-functional and dangerous: under coercion it exposes real subject records instead of protecting them. (Operator-facing; no remote attacker.)
- **Counterevidence checked:** None found; `onDecoyUnlock` is passed from `app.dart` only, and no `Route.decoy*` or decoy repository exists in the route enum (`app.dart:22-108`).
- **Verification method:** Source proof.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Either implement a genuine decoy profile (separate empty/demo SQLite store and dataset, no access to real paths/repos) or remove the decoy PIN path and the "decoy" documentation until implemented; make the normal and decoy callbacks mutually exclusive.
- **Regression test:** With decoy enabled: entering the decoy PIN shows only decoy records; real shard path is never opened in that session; entering `0000` does not reach `Route.search` with real data.
- **Limitations / severity rationale:** Medium: functional failure of a safety/security feature with direct exposure consequence in a realistic scenario; requires local access.

### [BUG-002] Demo security screens assert hard-coded "PASSED / ACTIVE / ARMED" security verdicts and accept any tap as a stealth "override code"
- **Severity:** Low
- **Evidence status:** PROVEN_BY_CODE
- **Category / affected domain:** Functional / truth-rule UX (repo's own security property in `SECURITY.md:21-26`) — Unclassified
- **Platform / build mode (if relevant):** All platforms
- **Exact location:** `lib/screens/security/tamper_detection_screen.dart:27-73,91-95`; `lib/screens/security/self_destruct_screen.dart:61-63,146-151`; `lib/screens/security/steganography_screen.dart:89-95`
- **Affected symbols and call sites:** `_protections`/`_detections` const lists; `SelfDestructScreen` keep-alive button; `SteganographyScreen` override button. Routes registered at `app.dart:509-519`; all three routes show `DemoDataBanner` (`app.dart:178-205,259-260`)
- **Evidence:**
  ```
  const List<_TamperItem> _detections = <_TamperItem>[
    _TamperItem(
      title: 'Kernel / Magisk Root Integrity',
      detail: 'SafetyNet / Play Integrity API verified hardware attestation',
      icon: Icons.check_circle,
      color: FbiColors.successGreen,
      statusBadge: 'PASSED',
    ),
  ```
  ```
                actions: const [
                  TacticalBadge(text: 'ARMED: 30 DAYS', color: FbiColors.alertCrimson),
                ],
  ```
  ```
    TacticalButton(
      text: 'Send Keep-Alive Heartbeat (Reset 30-Day Timer)',
      icon: Icons.security,
      expand: true,
      onClick: () => onBack?.call(),
    ),
  ```
  ```
                          TacticalButton(
                            text: 'Enter Stealth Override Code',
                            icon: Icons.lock_open,
                            isPrimary: false,
                            expand: true,
                            onClick: () => setState(() => _unlocked = true),
                          ),
  ```
- **Trace (security/business findings):** SOURCE: static `const` UI data (no computation) → PATH: screen renders `ACTIVE`/`PASSED`/`CLEAN`/`ARMED` badges while the native engine reports no detector (`rust-core/src/security_engine.rs:28-37` "No Play Integrity / root / Frida detector is connected"; `ffi.rs:230` `fbi_tamper_check` = unavailable) → SINK: operator may believe root/integrity checks passed or that a wipe timer is armed.
- **Expected behavior:** Per `SECURITY.md:21-26` "no fabricated records, scores, locations or results" and "screens without a real source show the DemoDataBanner"; content should state "not implemented/unavailable" rather than affirmative verdicts, and an override prompt should not unlock without a code.
- **Actual behavior:** Hard-coded positive verdicts rendered; "Enter Stealth Override Code" flips `_unlocked = true` with no input field or verification; keep-alive "Reset 30-Day Timer" merely navigates back (`onBack?.call()`); no timer/wipe exists (`security_engine.rs:17-26`, `ffi.rs:311-314` return unavailable/false). Mitigation: all three routes do display the visible `DemoDataBanner` ("DEMO DATA — NOT REAL INTELLIGENCE") at the top.
- **Preconditions and reachable execution path:** Security hub → any of the three screens.
- **Trigger:** Open the screen (all verdicts displayed immediately); tap the stealth override button (unlocks with no code).
- **Root cause:** Kotlin demo screens ported 1:1 as static widgets; only the global banner communicates demo status; inner texts still assert factual security states.
- **Impact and affected scope:** Operator misjudgment about device integrity / data destruction; no data loss or exploit by itself. Demo banner reduces severity.
- **Counterevidence checked:** `DemoDataBanner` is visibly rendered for these routes (`app.dart:178-205` does not include `tamperDetection`, `steganography`, `selfDestruct`; `app.dart:259-260` inserts it). No real detector/wipe/schedule exists in code (confirmed in `security_engine.rs`, `ffi.rs`).
- **Verification method:** Source proof + native-side corroboration.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Replace static verdict lists with the real engine answer (`fbi_tamper_check` → "unavailable: no integrity provider connected"); label the screens as staging/demo in-page; implement a `TextField` + verification for the override (or disable the button); have the keep-alive button state "not implemented in this build" instead of navigating silently.
- **Regression test:** Widget test: TamperDetectionScreen shows "unavailable" when engine reports no detector; tapping "Enter Stealth Override Code" without a valid code must not unlock.
- **Limitations / severity rationale:** Low because the banner truth-rule mitigation is present and screens are clearly in demo-hub navigation; still worth fixing to avoid false confidence.

### [UX-001] "DEMO DATA — NOT REAL INTELLIGENCE" banner is displayed over the real-data Map screen
- **Severity:** Low
- **Evidence status:** PROVEN_BY_CODE
- **Category / affected domain:** Truth-rule labeling / UX (Unclassified)
- **Platform / build mode (if relevant):** All platforms
- **Exact location:** `lib/app.dart:178-205` (allow-list omits `Route.map`) + `lib/app.dart:259-260`; `lib/screens/field/map_screen.dart:141-199`
- **Affected symbols and call sites:** `_FbiAppState.build` `hideDemoBanner` list; `MapScreen._loadSubject`
- **Evidence:**
  ```
          Text(
            'DEMO DATA — NOT REAL INTELLIGENCE',
  ```
  (`fbi_theme.dart:791-792`; rendered by `const DemoDataBanner()` at `app.dart:260` when the route is not allow-listed)
  ```
    setState(() {
      _loadingSubject = true;
      _subjectError = null;
      _subjectPin = null;
    });
    final result = await FbiRepository.record(widget.uid);
    if (!mounted) return;
  ```
  ```
          if (geoParts.isNotEmpty) {
            final geo = await GeocodingService.instance.geocode(geoParts);
            if (geo is RepoSuccess<GeoPointResult>) {
              lat = geo.value.latitude;
              lng = geo.value.longitude;
              sourceNote = 'Approximate geocoded centroid from ${geo.value.source}';
            }
  ```
- **Trace (security/business findings):** SOURCE: real record `latitude`/`longitude` from `FbiRepository.record` and opt-in pincode/geocode (documented "approximate" with source note) → PATH: `MapScreen` renders pins with source notes → SINK: app root shows "DEMO DATA — NOT REAL INTELLIGENCE" banner because `Route.map` isn't allow-listed.
- **Expected behavior:** Real-data routes should be in the `hideDemoBanner` list and show the engine status line instead (per README/`SECURITY.md` truth rules); only screens not backed by real data should show the demo banner.
- **Actual behavior:** The Map screen is faithful real data but is labeled "NOT REAL INTELLIGENCE".
- **Preconditions and reachable execution path:** Profile → Map (uid > 0).
- **Trigger:** Open Map from a real record; banner reads demo data while an actual record pin/centroid with source note is shown.
- **Root cause:** `Route.map` missing from `hideDemoBanner` set in `app.dart:178-205` (all other reviewed real screens are included).
- **Impact and affected scope:** Operator distrust / confusion about real map data provenance; no data corruption.
- **Counterevidence checked:** `MapScreen` genuinely calls `FbiRepository.record` (`map_screen.dart:141`) and opt-in `PincodeService`/`GeocodingService` with explicit "Approximate … from <source>" notes (`:158-181`), and refuses to guess when no coordinates exist (`:187-189`). So it is a real screen.
- **Verification method:** Source proof.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Add `route == Route.map` to `hideDemoBanner`; optionally audit other real screens for the same omission (only `map` was confirmed real-and-not-allow-listed in reviewed files; `reverseSearch` is genuinely demo: `reverse_search_screen.dart:1-2,23-61`).
- **Regression test:** Widget test: `FbiApp` at `Route.map` does not render `DemoDataBanner`.
- **Limitations / severity rationale:** Low: labeling inconsistency, not data fabrication; the banner is over-cautious rather than unsafe.

---

## 10. Build, native and dependency findings

### [BUILD-001] Android release build is signed with the debug keystore
- **Severity:** Medium
- **Evidence status:** VERIFIED_CONFIGURATION
- **Category / affected domain:** Release configuration / build integrity
- **Platform / build mode (if relevant):** Android `release`
- **Exact location:** `android/app/build.gradle.kts:32-37`
- **Affected symbols and call sites:** `android.buildTypes.release.signingConfig`
- **Evidence:**
  ```
      buildTypes {
          release {
              // TODO: Add your own signing config for the release build.
              // Signing with the debug keys for now, so `flutter run --release` works.
              signingConfig = signingConfigs.getByName("debug")
          }
      }
  ```
- **Trace (security/business findings):** SOURCE: default Android debug keystore (`~/.android/debug.keystore`, public default password, not secret) → PATH: Gradle signs release artifacts with it → SINK: distributed APK/AAB cannot be trusted as uniquely produced by the maintainer; cannot be published/updated consistently on Play; anyone can produce an update signed with the same publicly known debug key (on devices that install it).
- **Expected behavior:** Release builds signed with a private release keystore stored outside the repo (`key.properties`, excluded via `.gitignore`), `signingConfigs.release` configured and referenced.
- **Actual behavior:** `signingConfigs.getByName("debug")` used; TODO acknowledges it.
- **Preconditions and reachable execution path:** `flutter build apk --release` (on an authorized PC) produces a debug-signed artifact; any distribution leaks debug-key signature identity.
- **Trigger:** Build release APK → `apksigner verify --print-certs` shows Android Debug certificate.
- **Root cause:** Template default left in place.
- **Impact and affected scope:** Release distribution/update security and store acceptance; no direct runtime crash.
- **Counterevidence checked:** No `signingConfigs.release` block exists in the file; no `key.properties` present; `minifyEnabled` not enabled (defaults false) — note also no R8 keep rules configured because minify is off; `INTERNET` permission is present in the main manifest (good, no release-only network failure).
- **Verification method:** Gradle configuration inspection.
- **Runtime verification outcome:** Not executed (no Gradle permitted).
- **Recommended correction:** Create a release keystore, load it from `key.properties` (gitignored), add `signingConfigs.create("release")`, reference it; enable R8 with required keep rules only after testing on an authorized machine.
- **Regression test:** `apksigner verify --print-certs app-release.apk` shows the release certificate, not `CN=Android Debug`.
- **Limitations / severity rationale:** Medium: build/release trust and publishability issue for an intel app; not an app-code exploit.

### [BUILD-002] iOS/web packaging left with starter-template identity; missing Face ID usage description for `local_auth`
- **Severity:** Low
- **Evidence status:** VERIFIED_CONFIGURATION
- **Category / affected domain:** Platform configuration / UX (BUILD + iOS auth)
- **Platform / build mode (if relevant):** iOS, web
- **Exact location:** `ios/Runner/Info.plist:7-8,15-16,44-51`; `web/index.html:21,26,32`
- **Affected symbols and call sites:** `CFBundleDisplayName`, `CFBundleName`; `local_auth` call `app.dart:145-154` (`biometricOnly: true`); web `<title>`/meta
- **Evidence:**
  ```
  	<key>CFBundleDisplayName</key>
  	<string>ToDo</string>
  	...
  	<key>CFBundleName</key>
  	<string>todo_with_grab</string>
  ```
  ```
    <meta name="description" content="A demo app for Grab.">
    ...
      <meta name="apple-mobile-web-app-title" content="ToDo">
    ...
      <title>ToDo</title>
  ```
  Info.plist permission keys present: `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription` (`:44-51`). **`NSFaceIDUsageDescription` absent** from the whole file; `NSAppTransportSecurity` not present (no ATS bypass — good).
- **Trace (security/business findings):** SOURCE: platform metadata keys → PATH: iOS home screen shows "ToDo"; iOS checks for `NSFaceIDUsageDescription` when `LocalAuthentication` evaluates Face ID → SINK: Face ID unlock on Face ID devices cannot succeed without the declaration (per Apple's documented requirement for `LAContext` Face ID; `local_auth` exposes errors to the app, `app.dart:163-167` shows a snackbar).
- **Expected behavior:** App identity "FBI Intelligence" across iOS/web; `NSFaceIDUsageDescription` present because the app uses `local_auth` with `biometricOnly: true`.
- **Actual behavior:** Template strings in place; Face ID key missing.
- **Preconditions and reachable execution path:** iOS build → Face ID device → operator taps "BIOMETRIC AUTHENTICATION" on lock screen (`lock_screen.dart:206-233`).
- **Trigger:** On an iPhone with Face ID, tap the biometric unlock; without the usage string Face ID evaluation fails.
- **Root cause:** Only the Android/Flutter metadata was customized; iOS/web files left at project-generator defaults; Info.plist permission set not updated for `local_auth`.
- **Impact and affected scope:** Face ID users must fall back to PIN; wrong app name on iOS home screen/web tab (user confusion/misattribution).
- **Counterevidence checked:** README says iOS permission strings exist for camera/mic/speech — true; none for Face ID. `NSFaceIDUsageDescription` is independent of those. Runtime failure not reproduced (needs device/macOS).
- **Verification method:** Plist/HTML configuration inspection.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Set `CFBundleDisplayName`/`CFBundleName` and web title/meta to the real app identity; add `NSFaceIDUsageDescription` with an operator-facing reason; align `manifest.json`/`web` metadata.
- **Regression test:** iOS build shows app name on home screen; Face ID unlock succeeds on device after adding the key; `plutil -p Info.plist` includes `NSFaceIDUsageDescription`.
- **Limitations / severity rationale:** Low: falls back to PIN, identity only; configuration proven, runtime effect inferred from documented platform requirement (see NV-01).

### [BUILD-003] No lockfiles committed (`pubspec.lock`, `Cargo.lock`)
- **Severity:** Low
- **Evidence status:** VERIFIED_CONFIGURATION
- **Category / affected domain:** Supply chain / build reproducibility
- **Platform / build mode (if relevant):** All
- **Exact location:** repository root listing; `pubspec.yaml:6-64`; `rust-core/Cargo.toml:1-21`
- **Affected symbols and call sites:** Dependency resolution for `flutter pub get`, `cargo build`
- **Evidence:** Directory listings contain no `pubspec.lock` and no `rust-core/Cargo.lock`:
  - `pubspec.yaml` uses caret ranges for 30 packages (e.g. `encrypt: ^5.0.3`, `flutter_secure_storage: ^9.2.2`, `mobile_scanner: ^7.5.0`, `file_picker: ^13.6.0`).
  - `rust-core/Cargo.toml` pins only major/minor ranges (`rusqlite = { version = "0.31" }`, `zstd = "0.13"`, `ring = "0.17"`, `jni = { version = "0.21" }`, ...).
- **Trace (security/business findings):** SOURCE: unpinned caret/semver ranges without lockfiles → PATH: each fresh `pub get`/`cargo build` may resolve newer patch/minor versions (including transitive) → SINK: unreviewed code/dependency changes enter shipped binaries; build non-reproducibility.
- **Expected behavior:** Application lockfiles committed so releases build from reviewed versions.
- **Actual behavior:** Files absent from the delivered repository (no `.gitignore` either — SEC-004).
- **Preconditions and reachable execution path:** Any build on another machine.
- **Trigger:** `flutter pub get` / `cargo build` at a later date; resolved graph differs from audited `pubspec.yaml`.
- **Root cause:** Lockfiles not included in the delivered snapshot (or ignored/never generated).
- **Impact and affected scope:** Supply-chain opacity; cannot confirm advisory-free dependency versions in this audit (see §14).
- **Counterevidence checked:** Versions were not verified against advisories; **no CVE claims are made**. This is a reproducibility defect only.
- **Verification method:** File-presence check against package-manifest expectations.
- **Runtime verification outcome:** Not executed.
- **Recommended correction:** Generate and commit `pubspec.lock` and `rust-core/Cargo.lock`; in CI build with `--locked`/`--enforce-lockfile`; run dependency audit on an authorized machine.
- **Regression test:** CI fails if lockfile changes without review; `cargo build --locked` and `flutter pub get --enforce-lockfile` succeed from a clean checkout.
- **Limitations / severity rationale:** Low: dependency risk is real but unquantified here; no fabricated advisory.

---

## 11. Performance, reliability, UI and maintainability findings

### [PERF-001] Synchronous FFI / SQLite work on the UI isolate (startup 24-shard open, search, dossier, graph)
- **Severity:** Low
- **Evidence status:** PROVEN_BY_CODE (blocking call placement proven; user-perceived impact **not measured**)
- **Category / affected domain:** Reliability / responsiveness (M9 performance class; no measurement claimed)
- **Platform / build mode (if relevant):** All native platforms
- **Exact location:** `lib/main.dart:43-50`; `lib/data/offline/rust_bridge_ffi.dart:102-115,130-140,192-197,211-230`; `lib/data/offline/fbi_repository.dart:24-31,67-85,88-108`; `rust-core/src/database.rs:89-116,168-211`
- **Affected symbols and call sites:** `_FbiRootState._initEngine` → `FbiRepository.configure` → `RustBridge.init` → `fbi_init_engine` (opens 24 SQLite DBs + 5 PRAGMAs each); `FbiRepository.search/record/graph` → `RustBridge.search/...` → engine queries across 24 shards
- **Evidence:**
  ```
  Future<void> _initEngine() async {
    // Opens fbi_local.db and seeds relation/governance tables. Falls back to
    // the in-memory repositories silently if storage is unavailable.
    await LocalDatabase.init();

    // The shard path is explicit configuration — never guessed. See README.
    final path = await FbiRepository.shardPath();
    if (path == null) {
      _engineStatus =
          'DATA UNAVAILABLE — set ssd_path in filesDir/fbi_config.json';
    } else {
      final result = await FbiRepository.configure(path);
  ```
  ```
  static Future<RepoResult<String>> configure(String shardPath) async {
    if (RustBridge.instance.init(shardPath)) {
      return RepoSuccess(shardPath);
    }
    return RepoFailure(
      'Could not open the 24 SQLite shards at $shardPath',
    );
  ```
  ```
  bool init(String ssdPath) {
    final fn = _lookup<_Bool1C, _Bool1D>('fbi_init_engine');
    if (fn == null) {
      _initialized = false;
      return false;
    }
    final pointer = ssdPath.toNativeUtf8();
    try {
      _initialized = fn(pointer) != 0;
      return _initialized;
    } finally {
      calloc.free(pointer);
    }
  ```
  `DatabaseManager::open_shards` runs `Connection::open` + PRAGMA batch in a `for i in 1..=24` loop (`database.rs:93-114`) synchronously before returning to Dart. All `FbiRepository` methods are `async` but call the synchronous FFI directly (no `Isolate.run`/`compute`); the Rust side holds a process-wide `Mutex` (`lib.rs:39`), so calls serialize.
- **Expected behavior:** Blocking file I/O and 24 DB opens should run off the UI isolate (or be split/deferred) so the splash/route transitions do not stall; search/graph queries should run in a background isolate.
- **Actual behavior:** The whole open/query runs on the platform main isolate. The example config path (`fbi_config.example.json`: `/storage/emulated/0/...`) is shared/external storage, where I/O latency is typically higher than app-private storage.
- **Preconditions and reachable execution path:** Cold start with a configured 24-shard path → `_initEngine` during splash; every Search/Profile/Graph operation.
- **Trigger:** Launch app with 24 shards present (cold page cache) → splash remains until all 24 shards open; run a broad FTS search → frame drops while `fbi_search_records` runs.
- **Root cause:** Synchronous FFI calls invoked on the UI isolate inside `async` functions.
- **Impact and affected scope:** Potential startup jank/ANR on slow storage and UI stutter on large FTS/ZSTD payloads; magnitude unmeasured (dataset sizes and device not available).
- **Counterevidence checked:** `main.dart` shows splash during init (mitigates perceived freeze but not ANR); Rust searches are bounded (`limit.clamp(1, 200)`, SQL `LIMIT 50–200`), so worst case is bounded per query, but 24-shard fan-out + FTS5 trigram + up to 200 decompressed ZSTD payloads per call remains main-isolate work. No timing evidence exists — this is a static code-proven placement issue, not a measured bottleneck.
- **Verification method:** Source proof (call graph).
- **Runtime verification outcome:** Not executed (no profiling possible).
- **Recommended correction:** Run `fbi_init_engine` and query calls via `Isolate.run` (FFI is isolate-safe if each isolate resolves its own symbols and the engine mutex is shared in-process; verify) or make the Rust layer expose a worker; alternatively show a splash and open lazily; measure with DevTools on an authorized device.
- **Regression test:** Flutter performance test / trace: cold start with 24 shards shows no frame > 16 ms attributable to engine init; search on 100k records stays off the UI thread.
- **Limitations / severity rationale:** Low because no ANR/frame metrics were measured; if the real shard set is large this may warrant Medium after profiling.

### Other observations (Info)

#### [INFO-001] Online enrichment cache stores third-party lookup PII in plaintext SQLite (opt-in only)
- **Severity:** Info
- **Evidence status:** PROVEN_BY_CODE
- **Location:** `lib/data/online/online_client.dart:90-138` (`online_enrichment_cache`: `query_value`, `payload_json`); `lib/data/online/online_client.dart:236-239` (default off); `lib/data/online/pincode_service.dart:96-110` (`pincode_cache`)
- **Evidence:**
  ```
  @override
  Future<OnlineCacheEntry?> read(String cacheKey) async {
    final db = LocalDatabase.db;
    if (db == null) return null;
    final rows = await db.query(
      'online_enrichment_cache',
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
      limit: 1,
    );
  ```
  ```
  Future<bool> isEnabled() async => (await _prefs).getBool(enabledPrefKey) ?? false;
  ```
- **Notes:** When the operator enables online mode, subject queries (pincode/address/email/handle/IP) are sent to third-party public APIs and results are cached unencrypted in `fbi_local.db` (`query_value`, `payload_json`). This is documented opt-in behavior (README_FLUTTER "Hybrid mode"; Settings toggle + cache clear). Combined with SEC-003, backup can copy this cache. Not a defect per stated design; consider excluding the cache from backup or encrypting it. No API key leak: `ApiKeyStore` uses `flutter_secure_storage` with `encryptedSharedPreferences: true` (`api_key_store.dart:11-44`).

#### [INFO-002] RBAC/access-policy schema is present but not enforced by the client
- **Severity:** Info
- **Evidence status:** PROVEN_BY_CODE
- **Location:** `database/schema/24_access_control.sql:5-100`; `lib/models/schema_extensions.dart:180-218`; `lib/data/offline/extension_repository.dart:84-97`
- **Evidence:** grep for `role_permissions|access_policies|user_permission_overrides|permission_audit` in `lib/` returns only table-spec/seed references; no permission decision function exists. `fbi_check_user_role` is an unavailable stub (`ffi.rs:292-295`).
- **Notes:** All data on the device is accessible to whoever passes the lock gate (SEC-001); role separation is a schema artifact/manual CRUD only. For a single-operator offline build this is acceptable design, but it means `RoleBasedAccessScreen` and the RBAC tables must not be represented as an enforced authorization boundary.

#### [INFO-003] No `catch_unwind` at the Rust `extern "C"` boundary
- **Severity:** Info (hardening)
- **Evidence status:** PROVEN_BY_CODE
- **Location:** `rust-core/src/ffi.rs:52-342` (all exports); grep `catch_unwind` in `rust-core/` → 0 matches
- **Evidence:** Exports call fallible Rust APIs that return `Result`, and null pointers are validated (`c_str`, `ffi.rs:20-28`); however any panic (e.g., from a future rusqlite/zstd edge case or a poisoned/unexpected state) inside an `extern "C"` function would unwind across the C ABI and abort the process instead of returning error JSON.
- **Notes:** No reachable panic was found in the audited paths (`DatabaseManager::default` panics at `database.rs:728-732` but has no callers; `shard_for` modulo is safe because `open_shards` enforces 24 shards). Recommend wrapping each export in `std::panic::catch_unwind(AssertUnwindSafe(...))` and mapping panics to the standard error JSON envelope; `ZstdCodec::decompress` (`zstd_codec.rs:31-38`) also has no output-size cap, relevant only if shard payloads are considered untrusted (they are local files; `save_record` compresses engine-written JSON).

---

## 12. Attack chains (verified findings only)

### Chain 1 — "Physical access → full dossier exfiltration"
- **Finding IDs:** SEC-001, SEC-002
- **Steps:**
  1. **SEC-001** — Attacker obtains the APK/source knowledge of the universal unlock PIN (`1234`), or waits for a restart/session where the lock is displayed, and enters `1234`.
  2. **SEC-002** — If the legitimate operator had already unlocked the app and merely backgrounded it, no PIN is even required; the previously open dossier is visible on resume.
- **End impact:** Full read access to real PII dossiers, relations, crypto/financial records, scan/OCR flows on the device.
- **Combined severity:** High

### Chain 2 — "Cloud backup exfiltration of the local intel store"
- **Finding IDs:** SEC-003
- **Steps:**
  1. **SEC-003** — Device has Android backup enabled (default). `fbi_local.db` (relations, crypto wallets, consent/export audit, online cache), attachment metadata and plaintext attachment JPEGs under app support are included in the app's auto-backup dataset.
  2. Attacker with access to the user's cloud backup (or a restored device) extracts/restores the app data.
- **End impact:** Off-device exposure of subject PII and photos; encrypted drafts remain protected by the Keystore-bound key.
- **Combined severity:** Medium

### Chain 3 — "Coercion-safe decoy failure"
- **Finding IDs:** BUG-001, SEC-001
- **Steps:**
  1. Operator is coerced to unlock and enters the documented stealth/decoy PIN `0000` (**BUG-001**).
  2. The app ignores decoy semantics and routes to the real `Route.search` (**BUG-001**), exposing real subject records; the same is reachable with the known static PIN (**SEC-001**).
- **End impact:** Real subject data disclosed to a coercer; the advertised anti-coercion protection is absent.
- **Combined severity:** Medium

*(No chains constructed from unverified or Info items; unverified candidates excluded per Stage 5 rules.)*

---

## 13. Domain-specific findings

**Activated modules (evidence-based):**
- **M8 — Offline / local-first utility** (primary): `lib/main.dart` startup with local DB + 24 explicit shards; `lib/data/offline/*`; backup/storage findings SEC-003/SEC-004, crash-surface review.
- **M10 — Healthcare/personal data (personal-data PII baseline)**: Aadhaar/PAN/mobile/relations/finance/location tables in `database/database_schema.sql` and `database/schema/*.sql`; lock/backup/privacy findings SEC-001/SEC-002/SEC-003/INFO-001.
- **M4 — Fintech subset** (crypto wallet tracking, not a wallet/signing app): `crypto_repository.dart`, `crypto_explorer_service.dart`, crypto tables in `local_database.dart:106-199`. No seed/key storage or signing found in reviewed paths.
- **M3 — Digital-footprint subset**: `username_osint_service.dart`, `breach_service.dart`, `email_breach_screen.dart` (opt-in public-API lookups); no chat/social graph.
- **M9 — Consumed third-party APIs (client side)**: `online_client.dart` HTTPS transport, timeouts, opt-in gate — reviewed; no server component exists in scope.

**Module-specific findings:** All mapped to existing IDs — SEC-003/INFO-001 (M8/M10), SEC-001/SEC-002/BUG-001 (M8/M10 access), INFO-002 (RBAC schema not enforced), BUILD-003/INFO-003 (native/dependency). **No additional distinct root causes** in M4/M3/M9 reviewed code (no seed/private-key handling; no TLS bypass; parameterized SQL; secrets in secure storage).

---

## 14. Needs verification and blocked checks

| Candidate / check | Relevant source | Missing evidence | Safe validation next step |
|---|---|---|---|
| NV-01 Face ID unlock fails without `NSFaceIDUsageDescription` (BUILD-002) | `ios/Runner/Info.plist` | iOS device/macOS build; `local_auth` error path | Build on macOS, run on Face ID device, tap biometric unlock, record error |
| NV-02 No `catch_unwind` → any Rust panic aborts process (INFO-003) | `rust-core/src/ffi.rs` | Fuzz/negative tests, cargo build | On PC: `cargo test`, fuzz malformed JSON/DB payloads through FFI; add catch_unwind |
| NV-03 Runtime crash reproduction of all static sites (none proven) | `lib/**` | Flutter toolchain, device/emulator, crash logs | On PC: `flutter analyze`, `flutter test`, run app, exercise Search/OCR/QR/Profile/Graph with malformed data |
| NV-04 Startup/search main-isolate freeze duration (PERF-001) | `lib/main.dart`, `rust_bridge_ffi.dart` | 24 real shard DBs + device profiling | DevTools timeline/`flutter run --profile` on authorized device with production-like shards |
| NV-05 Release build integrity: R8/ProGuard, ABI packaging, release-only behavior | `android/app/build.gradle.kts`, `android/` | Gradle build, `apksigner`, `aapt2` | On PC: `flutter build apk --release`, inspect merges/manifest/ABIs; fix signing (BUILD-001) |
| NV-06 Dependency advisories and resolved versions | `pubspec.yaml`, `rust-core/Cargo.toml` (no lockfiles) | Network/advisory DB + lockfile generation | On PC: `flutter pub get` + `dart pub outdated`/OSV scan; `cargo audit`; commit lockfiles (BUILD-003) |
| NV-07 ZSTD decompression output cap (zip-bomb from malicious shard payload) | `rust-core/src/zstd_codec.rs:31-38` | Threat model for shard file tampering | On PC: craft tampered shard payload; decide cap; add bounded decompression |
| NV-08 Encrypted draft key invalidation/Keystore reset behavior | `lib/data/offline/draft_store.dart` | Device test after "clear data"/reinstall | Verify draft reads return explicit failure after key loss, no crash |
| BLOCKED `flutter --version`/`dart --version`/`flutter analyze`/`flutter test`/`cargo build`/`cargo test` | whole repo | Authorized PC/toolchain (phone policy forbids) | Run on authorized PC and attach results to this report |
| BLOCKED runtime/adb/crash-log capture | device | No device tooling/logs supplied | Provide `adb logcat -b crash` / `flutter run` stack trace for Mode B trace mapping |

---

## 15. Rejected candidates (transparency)

**Count of candidates rejected by Evidence Gate / false-positive / verification checks: 22** (10 individual guarded `.first` sites + 12 grouped/single candidate classes below).

Recurring rejection reasons (no sensitive data involved):
- **Guarded `.first` / `[0]` / `.last`** (10 sites): `qr_scan_screen.dart:53` (`isEmpty`), `cdr_csv_importer.dart:93` (`length < 2`), `ocr_scan_screen.dart:518` (`isNotEmpty`), `pincode_service.dart:149`, `geocoding_service.dart:140`, `geocoding_service.dart:193`, `graph_screen.dart:172`, `network_intel_service.dart:327`, `username_osint_service.dart:310`, `username_osint_service.dart:420` — all preceded by explicit emptiness/type guards.
- **`!` null asserts** (3 grouped): every reviewed site is guarded by a non-null check (`_error!`, `pin.primary!`, `report.pincode!`, `extensionDomainById('…')!` for const model ids) or inside try/catch (`draft_store.dart:136-143`), so no reachable `Null check operator` failure.
- **Unsafe external JSON casts** (2 grouped): `crypto_explorer_service.dart:755,813-837,885-887,901-902,956-959` and online parsers are guarded by `is Map`/`is List`/empty checks; errors surface as `FormatException` → `RepoFailure`.
- **`late` fields read before assignment** (1 grouped): all `late` fields reviewed (`crypto_screen`, `ner_screen`, `case_board`, `data_governance`, `family`, `schema_*`, `profile_screen`, `fbi_theme`) are initialized in `initState`/declaration before use.
- **Undisposed controllers/timers** (1 grouped): `profile_screen.dart:775-783`, `live_ocr_screen.dart:111-127,196-202`, `qr_scan_screen.dart:45-49`, `fbi_theme.dart:560-564` dispose correctly.
- **`setState`/context after `await`** (1 grouped): reviewed async paths guard with `if (!mounted) return;` (100+ matches inspected in key flows).
- **Hardcoded secrets / logging / TLS bypass / cleartext HTTP** (4): 0 matches in first-party code (patterns in Part 3A); only the audit-prompt file itself matched the TLS pattern.
- **SQL injection** (1): all `lib/data` queries parameterized or table names whitelisted by const specs (`governance_repository.dart:78-80,137-142`); Rust `reverse_search` column whitelist (`database.rs:232-245`), FTS query quoted/escaped (`database.rs:173-174`), `params!` binding.
- **`DatabaseManager::default` panic** (1): 0 call sites (`grep DatabaseManager::default|Default::default` → none); `open_shards` is the only constructor used (`database.rs:89-122`).
- **Shard modulo divide-by-zero** (1): `shards.len()` is always 24 after successful `open_shards` (`database.rs:93-114`).

---

## 16. Remediation plan

| Priority | Finding IDs | File / component | Recommended fix | Regression acceptance criteria |
|---|---|---|---|---|
| Today — High quick win | SEC-001 | `lib/screens/core/lock_screen.dart`, `lib/app.dart` | Enroll per-install PIN (salted slow hash in `flutter_secure_storage`); delete `'1234'`/`'0000'` constants; add retry backoff/lockout | Fresh install rejects 1234/0000; enrolled PIN unlocks; N failures lock out; no plaintext PIN stored |
| Today — High quick win | SEC-002, BUG-001 | `lib/app.dart` | `WidgetsBindingObserver` re-lock on pause/resume + inactivity; make decoy route a separate decoy store or remove it | Background→resume shows lock; decoy PIN never reaches real Search |
| This week — Medium | SEC-003 | `android/app/src/main/AndroidManifest.xml` (+ res xml) | `android:allowBackup="false"` and/or `dataExtractionRules` excluding `databases/`, `files/`; consider encrypting attachments | Manifest/`bmgr` show app not backup-eligible; attachments remain on-device |
| This week — Medium | BUILD-001 | `android/app/build.gradle.kts` | Configure release signing from gitignored `key.properties`; enable R8 with keep rules after testing | `apksigner` shows release cert; release build/test pass on PC |
| This week — Medium | SEC-004, BUILD-003 | repo root, `rust-core/` | Add `.gitignore` (env/config/keystore), `.env.example`; commit `pubspec.lock` + `Cargo.lock`; CI `--locked` | `git check-ignore` passes; clean CI build with lockfiles |
| Hardening backlog — Low | BUILD-002 | `ios/Runner/Info.plist`, `web/index.html` | Real app display name/title; add `NSFaceIDUsageDescription` | `plutil` key present; iOS home-screen name correct; Face ID works |
| Hardening backlog — Low | BUG-002 | security demo screens | Replace static verdicts with engine "unavailable" state; require real code input or disable override; fix keep-alive label | Widget tests: no "PASSED/ACTIVE" without detector; override locked |
| Hardening backlog — Low | UX-001 | `lib/app.dart:178-205` | Add `Route.map` to real-data banner allow-list | Widget test: Map route hides `DemoDataBanner` |
| Hardening backlog — Low | PERF-001 | `lib/data/offline/*`, `main.dart` | Move FFI init/search to isolate/worker; profile startup with real 24 shards | Trace shows no >16 ms UI-isolate engine work; ANR-free cold start |
| Hardening backlog — Info | INFO-001/002/003 | online cache, RBAC docs, `rust-core/src/ffi.rs` | Document RBAC as non-enforced or implement server/device policy; encrypt/exclude cache from backup; add `catch_unwind` to all exports + bounded ZSTD decompress | No cross-user expectation; fuzz tests return error JSON instead of abort |

Do not include `NEEDS_VERIFICATION` items (NV-01…NV-08) as confirmed remediation until validated.

---

## 17. Regression test plan

**Existing tests (listed, not reviewed/executed — `test/` has 11 files):** `indian_validators_test.dart`, `repositories_test.dart`, `pincode_service_test.dart`, `api_keys_test.dart`, `crypto_repository_test.dart`, `online_services_test.dart`, `extension_repository_test.dart`, `ocr_record_mapper_test.dart`, `qr_payload_test.dart`, `cdr_csv_importer_test.dart`, `duplicate_guard_test.dart` — **execution BLOCKED** on this phone; run on an authorized PC (`flutter test --no-pub`).

**Proposed regression tests (map 1:1 to confirmed findings):**

*Security / access*
- Positive: enrolled per-install PIN + biometric unlock succeed (SEC-001, SEC-002).
- Negative/boundary: `1234`, `0000`, empty, 1–3 digits, 5+ digits rejected; N wrong attempts trigger delay/lockout (SEC-001).
- Lifecycle: unlock → open dossier → `AppLifecycleState.paused`→`resumed` → lock screen shown, neutral route after re-unlock (SEC-002).
- Decoy: decoy PIN opens only decoy data; real `FbiRepository.ready()` path is never used in decoy session (BUG-001).
- Storage/backup (device test on PC): `aapt2` manifest shows `allowBackup=false`; `bmgr backupnow com.fbi.intel` not eligible; attachment/db files not in backup dataset (SEC-003).
- Release: `apksigner verify --print-certs` shows release cert; no debug cert (BUILD-001).
- Repo hygiene: `git check-ignore fbi_config.json .env`; `flutter pub get --enforce-lockfile`, `cargo build --locked` (SEC-004, BUILD-003).
- Platform: `plutil` contains `NSFaceIDUsageDescription`; iOS/web title/display name correct (BUILD-002).

*Crash / robustness (Mode B follow-up on PC)*
- Malformed engine JSON/empty `results`, missing shards, engine not initialised, corrupted encrypted draft envelope, malformed QR, empty CSV/PDF — no crash; explicit `RepoFailure`/UI error (NV-03, NV-08).
- Rust FFI fuzz: null pointers, invalid UTF-8, oversized limit, malformed JSON arguments — returns error JSON, never aborts (NV-02).
- ZSTD decompression of crafted payload over cap returns error (NV-07).
- Offline/online transitions: enable online with no network → timeout/stale-cache labeling; 401/500/malformed responses → explicit failure (existing online tests extended).
- Permission denial/revocation: camera/mic/biometric denial shows message, no crash (existing flows reviewed).

*Business invariants / data*
- Unavailable modules never fabricate values (engine `available:false` → UI unavailable).
- Map screen does not show `DemoDataBanner`; demo screens do (UX-001, BUG-002).
- Tamper/self-destruct/override screens show "unavailable"/no-code-free unlock once fixed (BUG-002).
- QR import writes only after confirmation; checksum is integrity-only (existing tests).

---

## 18. Final assessment and residual risk

**Audited:** Full repository tree inventory (291 files) with deterministic prescan across all of `lib/`, `rust-core/`, platform configs, database schema and scripts; in-depth read of 16 `lib/` files, 4 Rust files (+2 partial), Android main manifest/build config/MainActivity, iOS Info.plist, web index, RBAC schema, plus targeted reads of 19 further `lib/` files (ledger §4). **Not fully audited:** 76 `lib/` Dart files (47 demo screens/hubs, 12 models, 7 online services, 9 offline data files) received pattern prescan only; 7 Rust modules prescan only; Windows runner, 29 SQL schema files, 11 test files, 35 iOS files, 18 docs, 6 scripts and 15 assets not line-reviewed; runtime databases and native binaries unavailable.

**Residual risk:** The app is built with an unusually strong defensive baseline (explicit truth rules, parameterized SQL, secure storage, MAC-then-decrypt drafts, opt-in HTTPS-only online mode, guarded Flutter lifecycle code, honest "unavailable" native stubs). The material residual risks are the **hard-coded universal lock PIN with no re-lock (SEC-001, SEC-002, BUG-001)** and **Android default backup of plaintext local PII/attachments (SEC-003)**, plus release-signing/hygiene/configuration gaps (BUILD-001/002/003, SEC-004) and unverified runtime behavior (no analyzer/tests/builds/device runs were permitted on this phone).

**Explicit non-claims:** This report does **not** assert the app is secure, crash-free, compliant (DPDP/MASVS/OWASP), or production-ready. No CVEs, timings, coverage percentages, test results, stack traces, device logs or runtime reproductions are invented. No source, config, lockfile, migration or data file was modified; the only file written is `AUDIT_REPORT.md`.

---

## Appendix — file coverage, commands and evidence

### A. Commands / methods actually used (all read-only)
- `ls -la`, `find` (inventory/hidden-file check) — scope counts, `.gitignore`/lockfile absence, non-git status.
- `grep` (ripgrep) prescan over `lib/`, `rust-core/src`, `database/`, `scripts/`, `*.md` for: secrets, TLS bypass, `http://`, logging, `SharedPreferences`, `late`, `int.parse`, `.first/.last/firstWhere`, `mounted`, `setState`, `!` asserts, `as Type`, `print/debugPrint`, SQL calls, `catch_unwind`, `unwrap/expect/panic`, RBAC identifiers, `AppLifecycleState` — results summarized in §5/§15.
- Targeted `read` of the files listed in §4 (with line ranges).

### B. Files reviewed in depth (primary evidence)
- Dart: `lib/main.dart`; `lib/app.dart`; `lib/core/config.dart`; `lib/core/result.dart`; `lib/data/offline/rust_bridge.dart`; `rust_bridge_ffi.dart`; `rust_bridge_stub.dart`; `fbi_repository.dart`; `local_database.dart`; `draft_store.dart`; `qr_payload.dart`; `attachment_store.dart`; `lib/data/online/api_key_store.dart`; `online_client.dart`; `lib/screens/core/lock_screen.dart`; `lib/screens/security/self_destruct_screen.dart`.
- Partial/substantive: `lib/data/offline/governance_repository.dart:70-149`; `cdr_csv_importer.dart:60-119`; `lib/data/online/pincode_service.dart:120-179`; `geocoding_service.dart:120-209`; `crypto_explorer_service.dart:740-849,880-904`; `lib/screens/records/profile/profile_screen.dart:1-839`; `lib/screens/security/steganography_screen.dart:40-154`; `tamper_detection_screen.dart:20-99`; `lib/screens/core/settings_screen.dart:30-149`; `lib/screens/insights/predictive_link_screen.dart:60-139`; `sim_swap_screen.dart:40-139`; `lib/screens/field/map_screen.dart:95-209`; `lib/screens/capture/qrcode/qr_scan_screen.dart:30-109`; `lib/screens/capture/ocr/live_ocr_screen.dart:100-174`; `ocr_scan_screen.dart:490-549`; `lib/screens/records/relationship/reverse_search_screen.dart:1-100`; `lib/screens/osint/online_osint_hub_screen.dart:405-444`; `lib/screens/records/schema_domain_screen.dart:30-69`; `lib/theme/fbi_theme.dart:545-624,775-804`; `lib/models/governance.dart:125-184`.
- Rust: `rust-core/src/ffi.rs` (full); `security_engine.rs` (full); `search_engine.rs` (full); `zstd_codec.rs` (full); `Cargo.toml` (full); `lib.rs:1-85`; `database.rs:85-284,715-733`.
- Platform/DB: `android/app/src/main/AndroidManifest.xml`; `android/app/build.gradle.kts`; `android/app/src/main/kotlin/com/fbi/intel/MainActivity.kt`; `ios/Runner/Info.plist`; `web/index.html`; `database/schema/24_access_control.sql`; `database/database_schema.sql:1710-1769`.
- Docs/config: `pubspec.yaml`; `README_FLUTTER.md`; `SECURITY.md`; `fbi_config.example.json`; `agent.md`; this audit prompt.

### C. Coverage/blocked summary
- Enumerated: **291** project files under the scanned directories (+ root docs/config).
- Reviewed in depth: **16 Dart + 5 Rust/manifest files**; partial: **19 Dart + 2 Rust + 3 platform/DB**; prescan-only: **76 Dart, 7 Rust, remaining platform/schema/test/doc/asset files** (see §4).
- Runtime/build/test checks: **all BLOCKED** on this device (see §5, §14); no dependency advisory conclusions drawn.
- Source status baseline/final: no Git repository; no file was created, edited or deleted except this `AUDIT_REPORT.md`.
