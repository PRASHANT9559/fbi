-- ============================================================================
-- 27_backup_recovery.sql — P1 Backup, restore, DB health & integrity logs
-- ============================================================================

CREATE TABLE IF NOT EXISTS backup_history (
    backup_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    backup_path TEXT NOT NULL UNIQUE,
    backup_type TEXT NOT NULL DEFAULT 'full'
                CHECK (backup_type IN ('full', 'incremental', 'shard_snapshot', 'local_vault')),
    sha256_hash TEXT NOT NULL
                CHECK (length(trim(sha256_hash)) >= 4 AND sha256_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    size_bytes  INTEGER DEFAULT 0 CHECK (size_bytes >= 0),
    encrypted   INTEGER NOT NULL DEFAULT 1 CHECK (encrypted IN (0, 1)),
    key_alias   TEXT,
    created_by  TEXT NOT NULL,
    status      TEXT NOT NULL DEFAULT 'completed'
                CHECK (status IN ('in_progress', 'completed', 'verified', 'failed')),
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(key_alias)  REFERENCES biometric_keys(key_alias) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_backup_status ON backup_history(status);
CREATE INDEX IF NOT EXISTS idx_backup_key    ON backup_history(key_alias);
CREATE INDEX IF NOT EXISTS idx_backup_by     ON backup_history(created_by);

CREATE TABLE IF NOT EXISTS restore_history (
    restore_id              INTEGER PRIMARY KEY AUTOINCREMENT,
    backup_id               INTEGER NOT NULL,
    target_path             TEXT NOT NULL,
    restored_by             TEXT NOT NULL,
    verified_before_restore INTEGER NOT NULL DEFAULT 1 CHECK (verified_before_restore IN (0, 1)),
    status                  TEXT NOT NULL DEFAULT 'completed'
                            CHECK (status IN ('in_progress', 'completed', 'rolled_back', 'failed')),
    restored_at             DATETIME DEFAULT CURRENT_TIMESTAMP,
    notes                   TEXT,
    FOREIGN KEY(backup_id)   REFERENCES backup_history(backup_id) ON DELETE RESTRICT,
    FOREIGN KEY(restored_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_restore_backup ON restore_history(backup_id);
CREATE INDEX IF NOT EXISTS idx_restore_by     ON restore_history(restored_by);

CREATE TABLE IF NOT EXISTS database_health_checks (
    check_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    shard_id       INTEGER,
    target_name    TEXT NOT NULL,
    wal_pages      INTEGER DEFAULT 0 CHECK (wal_pages >= 0),
    freelist_count INTEGER DEFAULT 0 CHECK (freelist_count >= 0),
    page_size      INTEGER DEFAULT 65536 CHECK (page_size > 0),
    fts_rows       INTEGER DEFAULT 0 CHECK (fts_rows >= 0),
    master_rows    INTEGER DEFAULT 0 CHECK (master_rows >= 0),
    duration_ms    INTEGER DEFAULT 0 CHECK (duration_ms >= 0),
    checked_by     TEXT,
    status         TEXT NOT NULL DEFAULT 'healthy'
                   CHECK (status IN ('healthy', 'warning', 'critical')),
    checked_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(shard_id)   REFERENCES sync_state(shard_id) ON DELETE SET NULL,
    FOREIGN KEY(checked_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (shard_id IS NULL OR (shard_id > 0))
);

CREATE INDEX IF NOT EXISTS idx_db_health_target ON database_health_checks(target_name);
CREATE INDEX IF NOT EXISTS idx_db_health_shard  ON database_health_checks(shard_id);
CREATE INDEX IF NOT EXISTS idx_db_health_by     ON database_health_checks(checked_by);

CREATE TABLE IF NOT EXISTS integrity_check_history (
    integrity_id INTEGER PRIMARY KEY AUTOINCREMENT,
    shard_id     INTEGER,
    check_type   TEXT NOT NULL
                 CHECK (check_type IN ('quick_check', 'integrity_check', 'foreign_key_check', 'fts_rebuild')),
    passed       INTEGER NOT NULL CHECK (passed IN (0, 1)),
    duration_ms  INTEGER DEFAULT 0 CHECK (duration_ms >= 0),
    checked_by   TEXT,
    detail       TEXT,
    checked_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(shard_id)   REFERENCES sync_state(shard_id) ON DELETE SET NULL,
    FOREIGN KEY(checked_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (shard_id IS NULL OR (shard_id > 0))
);

CREATE INDEX IF NOT EXISTS idx_integrity_shard ON integrity_check_history(shard_id);
CREATE INDEX IF NOT EXISTS idx_integrity_by    ON integrity_check_history(checked_by);
