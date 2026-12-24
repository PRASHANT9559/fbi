# Changelog

All notable changes are documented here. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow
SemVer.

## [Unreleased]

### Added
- Root governance layer (README, CONTRIBUTING, SECURITY, CODEOWNERS, PR template).
- CI workflows for Flutter analyze/test/build and scheduled security scan.
- Architecture decision records under `docs/adr/` and dependency rules doc.
- Config templates (`fbi_config.example.json`, `.env.example`) and Makefile.
- One `index.dart` barrel per screen feature folder (explicit public surface).
- `lib/core/config.dart` (typed `FbiConfig`, single read point) and
  `lib/core/result.dart` (`RepoResult` moved out of `models/record.dart`).
- Six typed models extracted from the data layer: `draft`, `attachment`, `cdr`,
  `scan`, `qr`, `duplicate`. `lib/data/{offline,online}/index.dart` barrels.

### Changed
- `lib/data/`: 18 device-only files moved into `offline/`; 11 network files
  remain in `online/`. All imports, relative paths and doc references updated.
- `lib/screens/`: 51 screens grouped into 10 feature folders (ADR-0006);
  `app.dart` now imports 10 barrels instead of 51 files. No behaviour change.
- `lib/screens/records/`: `profile/`, `family/` and `relationship/` subfolders;
  `records/index.dart` exports the new paths.

## [1.0.0+1] — 2026-12-15

### Added
- Flutter/Dart port of the Kotlin/Jetpack Compose client across Android, iOS,
  web, Windows and Linux.
- C-ABI FFI surface (`rust-core/src/ffi.rs`) so Flutter can call the Rust engine.
- Offline-first search, dossier, graph and record editing backed by real
  SQLite shards with an explicit `DATA UNAVAILABLE` state.
- On-device OCR, QR import/share, encrypted drafts, CDR/CSV import, face
  detection and voice notes.
- Opt-in online enrichment (off by default) with cached, source-labelled results.
