-- ============================================================================
-- 28_online_cache.sql — Unified cache for opt-in online OSINT & enrichment
-- ============================================================================
-- Every cached response retains its explicit `source` label and `expires_at`
-- timestamp. Online enrichment never auto-overwrites offline shard records.
-- Flutter client storage note: before SQLite write, `cache_key` is replaced by
-- a keyed HMAC lookup token and `query_value` / `payload_json` are replaced by
-- AES-256-CBC + HMAC-SHA256 JSON envelopes (the envelope is valid JSON, so the
-- `json_valid(payload_json)` check still holds). Keys stay in Keystore/Keychain.
-- ============================================================================

CREATE TABLE IF NOT EXISTS online_enrichment_cache (
    cache_key        TEXT PRIMARY KEY,
    provider_id      TEXT NOT NULL,
    query_value      TEXT NOT NULL,
    payload_json     TEXT NOT NULL CHECK (json_valid(payload_json)),
    source           TEXT NOT NULL,
    status_code      INTEGER,
    hit_count        INTEGER NOT NULL DEFAULT 0 CHECK (hit_count >= 0),
    cached_at        DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_accessed_at DATETIME,
    expires_at       DATETIME
);

CREATE INDEX IF NOT EXISTS idx_online_cache_provider ON online_enrichment_cache(provider_id);
CREATE INDEX IF NOT EXISTS idx_online_cache_expiry   ON online_enrichment_cache(expires_at);
CREATE INDEX IF NOT EXISTS idx_online_cache_lookup   ON online_enrichment_cache(provider_id, query_value, expires_at);
