# Conversion status — Kotlin/Compose → Flutter

Source: `../fbi` (Kotlin, 38 screens, ~8.4k screen LOC).
Target: this project (`fbi_intel`, package `com.fbi.intel`).

## Done

| Area | Files |
| --- | --- |
| Toolchain setup | `pubspec.yaml` (`fbi_intel`, `ffi`, `sqflite`, `flutter_svg`, `qr_flutter`, `local_auth`, `intl`), `analysis_options.yaml`, Android id `com.fbi.intel`, minSdk 29 |
| Design system | `lib/theme/fbi_theme.dart` (colors, spacing, shapes, typography, all Tactical* widgets, `SvgIcon`, `DemoDataBanner`), `lib/theme/app_icons.dart` |
| Assets | `assets/svg/` — 1000 offline icons copied from the Kotlin app |
| Models | `lib/models/record.dart` (`RecordSummary`, `RecordDetail`, `GraphNode/Edge/Data`, `RepoResult`), `lib/models/family.dart`, `lib/models/governance.dart` |
| Data layer | `lib/data/offline/rust_bridge{,_ffi,_stub}.dart` (dart:ffi + safe stub), `lib/data/offline/fbi_repository.dart`, `lib/data/offline/indian_validators.dart`, `lib/data/offline/local_database.dart`, `lib/data/offline/family_repository.dart`, `lib/data/offline/governance_repository.dart` |
| Native bridge | `rust-core/src/ffi.rs` — 35 C-ABI exports (`fbi_init_engine`, `fbi_search_records`, `fbi_get_record`, `fbi_save_record`, `fbi_get_graph`, `fbi_detect_communities`, `fbi_get_ego_network`, `fbi_free_string`, …); JNI symbols untouched. `scripts/build_native.sh` stages `libdb_core.so`. |
| Root + navigation | `lib/main.dart`, `lib/app.dart` (`Screen`/`Route`, 8 module hubs, engine status line, demo banner logic, biometric unlock) |
| Core screens | `lock_screen.dart`, `search_screen.dart`, `profile_screen.dart`, `graph_screen.dart` — real engine data only |
| Local-data screens | `family_relationship_screen.dart`, `data_governance_screen.dart` — SQLite/sqflite CRUD |
| Demo screens | 32 ports under `lib/screens/` (search/graph advanced, AI, comms, financial, digital, team, field ops, reports, security) |
| Staging | `placeholder_screen.dart` + 22 `PlaceholderScreen` routes |
| Tests | `test/indian_validators_test.dart`, `test/repositories_test.dart` |

## Feature fidelity notes (verified by string/widget audit)

- All 38 source screens have a matching Dart screen class.
- 34 demo screens preserve their original strings, cards, tabs and lists.
- `MapScreen`, `CaseBoardScreen`, `SelfDestructScreen`, `SteganographyScreen`
  were re-ported faithfully after an audit found them simplified (tabs, pin/geofence
  data, whiteboard nodes, zeroization timeline and decoy-cover states are now present).
- Core screens use real engine data. Advanced analytics modules in Rust still
  return `Unavailable` (same as Kotlin) — no fake scores/results are produced.
- **Profile → Map** is wired: the `Map` button passes the profile uid through
  `Route.map` and `MapScreen` reads the record's real `latitude`/`longitude` via
  `FbiRepository.record(uid)`. If coordinates are absent, the UI says so instead
  of inventing a position. Demo pins are still shown below, under the app banner.
- `BiometricAuth.kt` (Android Keystore AES key) is replaced by `local_auth`'s
  biometric prompt in `app.dart`; the Keystore-backed key itself is not ported.
- Hub screens (AI, Comms, Financial, Digital, Team, Field Ops, Reports,
  Security) and the 22 `PlaceholderScreen` routes were only named/empty in the
  Kotlin `when` block; they are now navigable in Flutter.

## Hybrid online/offline layer

- `lib/data/online/online_client.dart` + `lib/models/online_intel.dart` — shared opt-in transport, unified `online_enrichment_cache` in `LocalDatabase`, TTL + `online_cache` / `stale_cache` source labels.
- Zero-key public providers wired (work immediately when Online Mode is enabled in Settings):
  - `lib/data/online/pincode_service.dart` (`api.postalpincode.in`)
  - `lib/data/online/ifsc_service.dart` (`ifsc.razorpay.com`)
  - `lib/data/online/geocoding_service.dart` (`nominatim.openstreetmap.org` fallback + `maps.googleapis.com` when `google_maps_api_key` is saved)
  - `lib/data/online/network_intel_service.dart` (`ipwho.is` IPv4 geo/ASN/proxy + `dns.google` MX/SPF + Gravatar)
  - `lib/data/online/username_osint_service.dart` (GitHub, GitLab, Reddit, Keybase, HN + X API v2 when `x_bearer_token` is saved)
  - `lib/data/online/breach_service.dart` (k-anonymity `api.pwnedpasswords.com` + `hibp_v3` when `hibp_api_key` is saved + free DNS MX/Gravatar)
  - `lib/data/online/crypto_explorer_service.dart` (Blockstream BTC + Blockscout ETH + CoinGecko INR)
  - `lib/data/online/profile_enrichment_service.dart` (concurrent dossier enrichment)
- Screens wired: `online_osint_hub_screen.dart` (`Route.onlineHub`), `profile_screen.dart` (`Enrich Online`), `map_screen.dart`, `crypto_screen.dart`, `email_breach_screen.dart`, `username_correlation_screen.dart`, `device_fingerprint_screen.dart`, `settings_screen.dart`, `api_keys_screen.dart`.
- `database/schema/22_online_cache.sql` added and merged into `database/database_schema.sql` (`23` schema files).
- `test/online_services_test.dart` and `test/api_keys_test.dart` cover parsers, caching, key gating and offline rejection without network calls.
- Online mode is OFF by default; the offline engine remains authoritative.

## Crypto profile UI

- `lib/models/crypto.dart` — wallet / transaction / exchange / alert models.
- `lib/data/offline/crypto_repository.dart` — sqflite + in-memory repositories; empty by default.
- `lib/screens/financial/crypto_screen.dart` — Wallets / Tx / Alerts / Exchanges tabs; manual
  wallet add with `source = manual`, delete, and explicit "no real data" states.
- `LocalDatabase` creates the crypto tables in `fbi_local.db`; `Route.crypto` is
  reachable from Financial Intelligence hub. `test/crypto_repository_test.dart`.

## API key management (hybrid expansion)

- `lib/data/online/provider_catalog.dart` — 12 providers; which need keys and
  which are offline/public. Only `postal_pincode` is wired.
- `lib/data/online/api_key_store.dart` — `flutter_secure_storage` (Keystore /
  Keychain), masked previews, no logging, no shard writes.
- `lib/screens/osint/api_keys_screen.dart` — reachable from `Settings → MANAGE API KEYS`.
- `Route.apiKeys` added to `app.dart`; Settings screen replaced the placeholder.
- `docs/ONLINE_PROVIDERS.md` — honest feature→API→key matrix, including the
  legal caveat that telecom/bank/government data cannot be unlocked by a key alone.
- `test/api_keys_test.dart` — catalog uniqueness and mask tests.

## Database schema split

`database/database_schema.sql` is generated from 29 domain files under
`database/schema/`: the original 12 (pragmas, personal master + field classifications,
relationship, identity + review/merge audit, social, finance, team/security + login/incident audit,
cases + status/review history, search/audit, alerts + rules/acks, governance + migration history,
views including `master_profile_restricted` & `case_summary_view`) plus 17 extension files —
vehicles, financial intelligence, communications, social/digital, graph analytics + prediction evals,
field ops, team tasks + sync conflicts, security vault (with timer confirmation safeguards),
map/geo, reports, privacy compliance (`22`), evidence chain (`23`), RBAC access control (`24`),
data quality (`25`), import pipeline (`26`), backup/recovery (`27`) and online cache (`28`).
Verified totals: 113 user tables, 7 views, 119 raw SQLite table entries.
`scripts/build_schema.py` regenerates the combined file; `scripts/verify_core.py`
and `scripts/verify_extensions.py` pass all checks.

## Not verifiable here

No `flutter`, `dart`, `cargo`, `rustc` or `java` in this environment, so
`flutter pub get`, `flutter analyze`, `flutter test` and the Rust rebuild were
not run. Code was written defensively (no `withOpacity`, no
`firstOrNull`/`lastOrNull`, no wildcard params, no escaped quotes).

## Next steps

1. `flutter pub get && flutter analyze && flutter test`
2. `scripts/build_native.sh android` and add `jniLibs` for every shipped ABI
3. Create `<app support dir>/fbi_config.json` with `{"ssd_path": "..."}` pointing
   at the discovered `part_*.db` shards
4. Fix any analyzer findings (expect mostly style/lint level)
5. Optional: replace `PlaceholderScreen` routes with real modules
   (Ego Network, Tower Mapping, Dark Web, Dead Man's Switch, Settings, …)