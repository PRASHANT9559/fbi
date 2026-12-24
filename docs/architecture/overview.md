# Architecture overview

## Strategy

Single repo, single Flutter package, one deployable across Android/iOS/web/
Windows/Linux, plus one internal Rust library (`rust-core`). **Modular
monolith first** — no microservices. The client owns UI and I/O; Rust owns heavy
computation and is reached only over a thin C ABI.

## Current layout

`lib/` is layered (`models/`, `data/`, `theme/`, `screens/`). `lib/screens/`
now groups 51 screens into 10 feature folders, each with an `index.dart` public
surface; `app.dart` imports only those barrels. `lib/data/` splits device-only
code into `offline/` and opt-in network code into `online/`.

```
lib/
  main.dart                  wiring only: config, DB seed, engine init
  app.dart                   routing + hubs only (thin)
  core/                      config.dart (typed, one read point), result.dart
  models/                    pure shared data types (no Flutter, no I/O)
                             record/crypto/family/governance/online_intel/
                             pincode/schema_extensions + draft/attachment/cdr/
                             scan/qr/duplicate (extracted from data layer)
  data/
    offline/                 repositories, FFI bridge, local DB, validators
                             + index.dart public surface
    online/                  opt-in HTTP services, API-key store, catalog
                             + index.dart public surface
  screens/
    core/                    splash, hub, settings, lock, placeholder
    records/                 search, profile, family, governance, schema tables
      profile/               profile_screen
      family/                family_relationship_screen
      relationship/          search_screen + reverse_search_screen
      (root)                 governance + schema table screens
    graph/                   graph, communities, comparison, temporal
    capture/                 OCR, QR, voice, face, CDR, drafts
    insights/                dashboard, anomaly, predictive, NER, IMEI, SIM swap
    financial/               UPI, mule, benami, crypto
    security/                self-destruct, tamper, steganography, fingerprint
    team/                    P2P sync, activity log, case board, roles
    osint/                   OSINT hub, breach, username, API keys
    field/                   map, geofence, proximity, timeline
    <feature>/index.dart     public surface of that feature
  theme/                     design system + shared widgets/theme tokens
rust-core/src/               engine; ffi.rs is the only C-ABI surface
database/schema/             numbered forward-only migrations
test/                        unit tests (mirrors lib/ as refactor proceeds)
```

Every folder holds 4–8 files (skill §11.2). Do not add a fourth layer to a thin
screen; scale structure to complexity.

## Dependency rule

Imports point inward; the right column may not import the left column:

| Layer | May import | Must not import |
|---|---|---|
| `screens/<feature>/*_screen.dart` | other features' barrels, `models`, `data`, `theme` | deep imports into another feature's folder |
| `data/offline/` | `models`, `rust_bridge*` | Flutter widgets, HTTP services |
| `data/online/` | `models`, `data/offline` (validators, local DB) | screens, direct shard writes |
| `models/` | nothing | everything else |
| `rust-core` | crates only | Dart, UI |

Cross-feature imports go through a feature's `index.dart` barrel, never into
another feature's internals. `rust-core/src/ffi.rs` is the only place that
defines C symbols; `lib/data/offline/rust_bridge*.dart` is the only Dart-side caller.

## Quality gates (enforced in CI)

- `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test`,
  `flutter build apk` — [ci.yml](../../.github/workflows/ci.yml).
- `cargo fmt --check`, `cargo clippy -D warnings`, `cargo test`, `cargo audit`.
- Dependency-direction checks and the line-limit rules in
  [CONTRIBUTING.md](../../CONTRIBUTING.md) are reviewed on every PR.

## Runbooks

Real data setup: [REAL_DATA_SETUP.md](../REAL_DATA_SETUP.md).
Build/native placement: [README_FLUTTER.md](../../README_FLUTTER.md).
