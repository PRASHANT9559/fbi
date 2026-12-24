# Architecture Decision Records

Short, one-decision-per-file records. Format: Title, Status, Context, Decision,
Consequences. Keep them current — a stale ADR is worse than none.

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-flutter-client.md) | Flutter/Dart client replaces Kotlin/Compose | Accepted |
| [0002](0002-rust-ffi-engine.md) | Rust engine exposed over a plain C ABI via `dart:ffi` | Accepted |
| [0003](0003-offline-truth-rule.md) | Offline-first truth rule; no fabricated data | Accepted |
| [0004](0004-shards-zstd.md) | Dynamic SQLite shards with ZSTD payloads, forward-only migrations | Accepted |
| [0005](0005-opt-in-online-enrichment.md) | Online enrichment is opt-in and never authoritative | Accepted |
| [0006](0006-feature-first-screens.md) | Feature-first split of `lib/screens/` | Accepted |
