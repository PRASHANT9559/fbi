-- ============================================================================
-- 00_pragmas.sql
-- Run first on every shard: WAL, page size and foreign keys.
-- ============================================================================

-- ============================================================================

-- FBI Intelligence App — Database Schema

-- Indian Citizen 360-Degree Master Profile (1.78 Billion Rows Ready)

-- ============================================================================



-- PRAGMA page_size MUST run before WAL / any page allocation, otherwise SQLite locks 4096.
PRAGMA page_size = 65536;

PRAGMA journal_mode = WAL;

PRAGMA synchronous = NORMAL;

PRAGMA cache_size = -64000;

PRAGMA temp_store = MEMORY;

PRAGMA busy_timeout = 5000;

PRAGMA journal_size_limit = 67108864;

PRAGMA foreign_keys = ON;

-- ============================================================================
-- Database configuration profiles & runtime diagnostics
-- Review recommendation: keep the runtime settings versioned and observable
-- instead of leaving PRAGMA values implicit and undocumented.
-- ============================================================================

CREATE TABLE IF NOT EXISTS database_config_profiles (
    profile_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    profile_code    TEXT NOT NULL UNIQUE,
    journal_mode    TEXT NOT NULL DEFAULT 'WAL'
                    CHECK (journal_mode IN ('DELETE', 'TRUNCATE', 'PERSIST', 'MEMORY', 'WAL', 'OFF')),
    synchronous     TEXT NOT NULL DEFAULT 'NORMAL'
                    CHECK (synchronous IN ('OFF', 'NORMAL', 'FULL', 'EXTRA')),
    cache_kib       INTEGER NOT NULL DEFAULT -64000,
    page_size       INTEGER NOT NULL DEFAULT 65536 CHECK (page_size > 0),
    temp_store      TEXT NOT NULL DEFAULT 'MEMORY'
                    CHECK (temp_store IN ('DEFAULT', 'FILE', 'MEMORY')),
    busy_timeout_ms INTEGER NOT NULL DEFAULT 5000 CHECK (busy_timeout_ms >= 0),
    foreign_keys    INTEGER NOT NULL DEFAULT 1 CHECK (foreign_keys IN (0, 1)),
    is_active       INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
    description     TEXT,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_db_config_single_active
    ON database_config_profiles(is_active) WHERE is_active = 1;

INSERT OR IGNORE INTO database_config_profiles
    (profile_code, journal_mode, synchronous, cache_kib, page_size, temp_store, busy_timeout_ms, foreign_keys, is_active, description)
VALUES
    ('field_default', 'WAL', 'NORMAL', -64000, 65536, 'MEMORY', 5000, 1, 1, 'Offline field shard default');

CREATE TABLE IF NOT EXISTS runtime_diagnostics (
    diagnostic_id INTEGER PRIMARY KEY AUTOINCREMENT,
    profile_code  TEXT,
    metric_name   TEXT NOT NULL,
    metric_value  TEXT,
    observed_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(profile_code) REFERENCES database_config_profiles(profile_code) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_runtime_diag_profile ON runtime_diagnostics(profile_code);
CREATE INDEX IF NOT EXISTS idx_runtime_diag_time   ON runtime_diagnostics(observed_at);
