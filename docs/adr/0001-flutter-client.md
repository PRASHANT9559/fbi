# 0001 — Flutter/Dart client replaces Kotlin/Compose

- **Status:** Accepted
- **Context:** The original client was Kotlin + Jetpack Compose (Android only).
  The team needs Android, iOS, web and desktop from one codebase.
- **Decision:** Ship a single Flutter app (`lib/`) and keep the Rust engine
  native. The Kotlin-era docs are historical and are being refreshed.
- **Consequences:** One UI codebase across platforms; the old JNI symbols are
  retained in Rust but are not used by Flutter. Platform code is thin host glue.
