# FBI — Field-Based Intelligence (Flutter client)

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
symbols from the main process. All calls are awaited on a dedicated worker
isolate, so shard opening, searches, ZSTD decompression and graph queries
never block the Flutter UI isolate; panics at the C ABI are caught and returned
as error JSON, and ZSTD decompression output is capped.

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
- The shared enrichment cache (`online_enrichment_cache`) stores a keyed lookup
  token and AES-256-CBC + HMAC-SHA256 envelopes for `query_value` and
  `payload_json`. Its key lives in Android Keystore / iOS Keychain via
  `flutter_secure_storage`; if secure storage is unavailable the lookup is not
  cached (plaintext is never written). Legacy plaintext rows are purged at
  startup, and the database is excluded from cloud backup/device transfer.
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
See `api_key.md` (root) and `docs/ONLINE_PROVIDERS.md` for the full feature/key matrix.

## Build & verify

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The Android host id is `com.fbi.intel` (minSdk 29), matching the original app.