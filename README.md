# FBI — Field-Based Intelligence

Offline-first investigative intelligence app. This repository contains the
**Flutter/Dart client** (all platforms) and the **Rust native engine** it talks
to over `dart:ffi`. It is a single deployable, single package — modular inside,
not a monorepo.

> **Read the build-status note first:** [docs/README.md](docs/README.md).
> The engine binary and the real data shards are **not** in this repo.
> Without them the app shows `DATA UNAVAILABLE`, never invented records.

## Quickstart (< 5 min to a `flutter analyze` baseline)

```bash
flutter pub get
flutter analyze
flutter test
```

To run against real data you must also build the native engine and point the
app at your own shards — see [README_FLUTTER.md](README_FLUTTER.md) and
[docs/REAL_DATA_SETUP.md](docs/REAL_DATA_SETUP.md). Full command list:
[Makefile](Makefile).

## Layout

```
lib/
  main.dart            entrypoint: config, DB seed, engine init, wiring only
  app.dart             navigation + module hubs (thin routing)
  core/                config loader + RepoResult (cross-cutting, no I/O in models)
  models/              shared data types (no I/O)
    record, crypto, family, governance, online_intel, pincode,
    schema_extensions, draft, attachment, cdr, scan, qr, duplicate
  data/
    offline/           repositories, FFI bridge, local DB, validators + index.dart
    online/            opt-in enrichment services + index.dart
  theme/               design system, icons, demo banner
  screens/             UI grouped by feature, one index.dart each (ADR-0006)
    core/ records/ graph/ capture/ insights/ financial/
    security/ team/ osint/ field/
rust-core/src/         engine: search, graph, zstd, security, analytics
database/schema/       numbered, forward-only SQLite migrations
test/                  unit tests (mirrors lib/ as refactor proceeds)
docs/                  architecture, ADRs, runbooks, product notes
scripts/               reproducible build/verify scripts
```

## Dependency direction

Dependencies point inward. A layer imports only the layer to its left:

```
screens (UI)  ->  data (repositories/bridge)  ->  models  ->  rust-core (C ABI)
```

- `screens/` must not open SQLite or call FFI directly.
- `models/` must not import Flutter, `dart:io`, or repository code.
- `data/` owns all I/O; `rust-core/` owns all heavy computation.
- Cross-cutting config lives in one place, never read ad hoc.

Full rules and the target tree: [docs/architecture/overview.md](docs/architecture/overview.md).

## Config and secrets

There are **no environment variables**. Runtime config is a single
`fbi_config.json` in the app support dir (`ssd_path`). Third-party keys live in
Android Keystore / iOS Keychain via `flutter_secure_storage`, never in source.
Templates: [fbi_config.example.json](fbi_config.example.json),
[.env.example](.env.example).

## Docs index

| Topic | Link |
|---|---|
| Build, features, on-device behaviour | [README_FLUTTER.md](README_FLUTTER.md) |
| System design (Kotlin-era, needs Flutter refresh) | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Decisions (ADRs) | [docs/adr/](docs/adr/) |
| Data setup / real shards | [docs/REAL_DATA_SETUP.md](docs/REAL_DATA_SETUP.md) |
| Contributing, limits, commit style | [CONTRIBUTING.md](CONTRIBUTING.md) |
| Security reporting | [SECURITY.md](SECURITY.md) |

## Licence

Private & confidential — internal use only. See [LICENSE](LICENSE).
