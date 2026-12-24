# 0005 — Online enrichment is opt-in and never authoritative

- **Status:** Accepted
- **Context:** Some geography/provider data is only available online, but the
  engine and shards must remain offline and authoritative.
- **Decision:** Online access is a separate layer, disabled by default, read
  through one abstraction in `lib/data/online/`. Results are cached, labelled
  with `source` (`postal_api` / `pincode_cache` / `stale_cache`) and never
  written to a shard automatically. Keys live in OS secure storage.
- **Conventions:** 8s timeout, explicit "approximate" note for centroids, and
  user confirms before any shard write.
- **Consequences:** Network failure degrades to cached data; the truth rule is
  unchanged. No API key is ever committed.
