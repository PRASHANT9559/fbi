# 0002 — Rust engine exposed over a C ABI via `dart:ffi`

- **Status:** Accepted
- **Context:** Flutter cannot call the Kotlin JNI symbols
  (`Java_com_fbi_ui_bridge_RustBridge_*`). Heavy search/graph work must stay in
  Rust for performance.
- **Decision:** `rust-core/src/ffi.rs` exports a plain C ABI
  (`fbi_init_engine`, `fbi_search_records`, `fbi_get_record`, `fbi_save_record`,
  `fbi_get_graph`, `fbi_free_string`, …). Dart calls it through `dart:ffi`;
  `lib/data/offline/rust_bridge*.dart` is the only Dart-side boundary.
- **Consequences:** FFI crate stays thin — convert types, call core, nothing
  else. A missing library produces an explicit error, never fabricated output.
