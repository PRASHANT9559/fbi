-- ============================================================================
-- 20_map_geo.sql — Pincode lookup cache + migration trails
-- ============================================================================
-- `pincode_cache` stores responses from the opt-in India Post API. It never
-- replaces shard data; `source` records where each row came from.
-- ============================================================================

CREATE TABLE IF NOT EXISTS geo_data_sources (
    geo_source_id INTEGER PRIMARY KEY AUTOINCREMENT,
    source_code   TEXT NOT NULL UNIQUE,
    display_name  TEXT NOT NULL,
    source_type   TEXT NOT NULL DEFAULT 'postal_api'
                  CHECK (source_type IN ('postal_api', 'offline_dataset', 'manual', 'survey')),
    trust_score   REAL DEFAULT 0 CHECK (trust_score >= 0 AND trust_score <= 1),
    license_note  TEXT,
    active        INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO geo_data_sources(source_code, display_name, source_type, trust_score, license_note) VALUES
    ('postal_api',     'India Post PINCODE API', 'postal_api',     0.9, 'Public postal service'),
    ('offline_dataset','Bundled PINcode dataset','offline_dataset',0.7, 'Offline reference data'),
    ('manual',         'Operator verified',      'manual',         0.8, 'Documented field verification');

CREATE TABLE IF NOT EXISTS pincode_cache (
    pincode    TEXT PRIMARY KEY,
    district   TEXT,
    state      TEXT,
    country    TEXT DEFAULT 'India',
    latitude   REAL CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),
    longitude  REAL CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0)),
    source     TEXT NOT NULL DEFAULT 'postal_api', -- postal_api | offline_dataset | manual
    cached_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME,
    FOREIGN KEY(source) REFERENCES geo_data_sources(source_code) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]')
);

CREATE INDEX IF NOT EXISTS idx_pincode_state  ON pincode_cache(state);
CREATE INDEX IF NOT EXISTS idx_pincode_expiry ON pincode_cache(expires_at);
CREATE INDEX IF NOT EXISTS idx_pincode_source ON pincode_cache(source);

CREATE TABLE IF NOT EXISTS migration_trails (
    trail_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER NOT NULL,
    from_location TEXT,
    to_location   TEXT,
    from_circle   TEXT,
    to_circle     TEXT,
    from_pincode  TEXT CHECK (from_pincode IS NULL OR from_pincode = '' OR from_pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]'),
    to_pincode    TEXT CHECK (to_pincode IS NULL OR to_pincode = '' OR to_pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]'),
    moved_at      DATETIME,
    detected_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    source        TEXT,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_migration_user ON migration_trails(user_uid);
CREATE INDEX IF NOT EXISTS idx_migration_time ON migration_trails(moved_at);

CREATE TABLE IF NOT EXISTS geo_cache_versions (
    version_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    source_code  TEXT NOT NULL,
    dataset_name TEXT NOT NULL,
    version_tag  TEXT NOT NULL,
    checksum     TEXT,
    row_count    INTEGER NOT NULL DEFAULT 0 CHECK (row_count >= 0),
    is_active    INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
    activated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(source_code) REFERENCES geo_data_sources(source_code) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE(source_code, dataset_name, version_tag)
);

CREATE INDEX IF NOT EXISTS idx_geo_version_source ON geo_cache_versions(source_code);
CREATE UNIQUE INDEX IF NOT EXISTS uq_geo_single_active_version
    ON geo_cache_versions(source_code, dataset_name) WHERE is_active = 1;
