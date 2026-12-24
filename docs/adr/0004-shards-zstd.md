# 0004 — Dynamic SQLite shards with ZSTD payloads, forward-only migrations

- **Status:** Accepted
- **Context:** ~1.2B+ records require parallel search and bounded storage.
- **Decision:** Data is split into any number of `part_*.db` SQLite shards
  (discovered dynamically; no fixed count such as 24); record payloads are
  ZSTD-compressed (`rust-core/src/zstd_codec.rs`). Schema changes live in
  `database/schema/NN_*.sql` as numbered, forward-only migrations and are
  reviewed like code. Seeds are separate from migrations.
- **Consequences:** Schema files are exempt from line limits but not from
  review. Never edit a migration after merge; add a new numbered file.
