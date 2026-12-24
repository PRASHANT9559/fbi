//! Sidecar databases: derived search index and durable delta overlay.

use anyhow::{Result, anyhow};
use rusqlite::{params, Connection};
use std::path::Path;

use super::{DELTA_FILE_NAME, DELTA_SCHEMA_VERSION, INDEX_FILE_NAME, INDEX_SCHEMA_VERSION};

const INDEX_SCHEMA_SQL: &str = "
CREATE TABLE IF NOT EXISTS index_meta(
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS shard_manifest(
    shard_no INTEGER PRIMARY KEY,
    file_name TEXT NOT NULL,
    file_size INTEGER NOT NULL DEFAULT 0,
    file_mtime_ns INTEGER NOT NULL DEFAULT 0,
    state TEXT NOT NULL DEFAULT 'pending',
    indexed_rows INTEGER NOT NULL DEFAULT 0,
    build_last_uid INTEGER NOT NULL DEFAULT 0,
    mobile_min INTEGER,
    mobile_max INTEGER,
    max_local_uid INTEGER,
    updated_at TEXT
);
CREATE TABLE IF NOT EXISTS exact_keys(
    key TEXT NOT NULL,
    kind TEXT NOT NULL,
    gid INTEGER NOT NULL,
    shard_no INTEGER NOT NULL,
    local_uid INTEGER NOT NULL,
    PRIMARY KEY(key, kind, gid)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS idx_exact_keys_gid ON exact_keys(gid);
CREATE VIRTUAL TABLE IF NOT EXISTS record_fts USING fts5(
    search_text,
    tokenize = 'unicode61 remove_diacritics 2',
    content = '',
    contentless_delete = 1
);
CREATE TABLE IF NOT EXISTS vocab(
    term TEXT UNIQUE NOT NULL,
    doc_count INTEGER NOT NULL
);
CREATE VIRTUAL TABLE IF NOT EXISTS vocab_fts USING fts5(
    term,
    content = 'vocab',
    content_rowid = 'rowid',
    tokenize = 'trigram'
);
CREATE VIRTUAL TABLE IF NOT EXISTS fts_vocab USING fts5vocab(record_fts, row);
";

const INDEX_DROP_SQL: &str = "
DROP TABLE IF EXISTS fts_vocab;
DROP TABLE IF EXISTS vocab_fts;
DROP TABLE IF EXISTS record_fts;
DROP TABLE IF EXISTS vocab;
DROP TABLE IF EXISTS exact_keys;
DROP TABLE IF EXISTS shard_manifest;
DROP TABLE IF EXISTS index_meta;
";

const DELTA_SCHEMA_SQL: &str = "
CREATE TABLE IF NOT EXISTS delta_meta(
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS delta_records(
    gid INTEGER PRIMARY KEY,
    shard_no INTEGER NOT NULL,
    local_uid INTEGER NOT NULL,
    payload TEXT NOT NULL,
    record_version INTEGER NOT NULL DEFAULT 1,
    is_deleted INTEGER NOT NULL DEFAULT 0,
    origin TEXT NOT NULL DEFAULT 'new',
    had_base INTEGER NOT NULL DEFAULT 0,
    updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_delta_records_active
    ON delta_records(is_deleted, shard_no);
CREATE TABLE IF NOT EXISTS delta_exact_keys(
    key TEXT NOT NULL,
    kind TEXT NOT NULL,
    gid INTEGER NOT NULL,
    PRIMARY KEY(key, kind, gid)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS idx_delta_exact_keys_gid ON delta_exact_keys(gid);
";

fn configure_sidecar(conn: &Connection, label: &str) -> Result<()> {
    conn.execute_batch(
        "PRAGMA journal_mode = WAL;
         PRAGMA synchronous = NORMAL;
         PRAGMA cache_size = -8192;
         PRAGMA temp_store = MEMORY;
         PRAGMA busy_timeout = 5000;
         PRAGMA foreign_keys = ON;",
    )
    .map_err(|e| anyhow!("Failed to configure {} sidecar: {}", label, e))
}

fn existing_schema_version(conn: &Connection, meta_table: &str) -> Result<Option<String>> {
    // Both meta tables share the same shape; the table name is a fixed
    // internal literal, never user input.
    let sql = format!("SELECT value FROM {} WHERE key = 'schema_version'", meta_table);
    let found: Option<String> = match conn.query_row(&sql, [], |row| row.get(0)) {
        Ok(value) => Some(value),
        Err(rusqlite::Error::QueryReturnedNoRows) => None,
        Err(rusqlite::Error::SqliteFailure(_, _)) => None,
        Err(error) => return Err(error.into()),
    };
    Ok(found)
}

/// Open the rebuildable derived index. On unreadable/unwritable media this
/// returns `None` and every search falls back to the base shards.
pub(super) fn open_sidecar_index(dir: &Path) -> Option<Connection> {
    let path = dir.join(INDEX_FILE_NAME);
    let mut conn = Connection::open(&path).ok()?;
    if let Err(error) = configure_sidecar(&conn, "index") {
        log::warn!("Derived index unavailable: {}", error);
        return None;
    }
    let existing = existing_schema_version(&conn, "index_meta");
    match existing {
        Ok(Some(version)) if version != INDEX_SCHEMA_VERSION => {
            // The derived index is rebuildable, so a version mismatch simply
            // discards stale derived tables.
            log::warn!(
                "Derived index schema {} != {}; rebuilding from shards",
                version,
                INDEX_SCHEMA_VERSION
            );
            if let Err(error) = conn.execute_batch(INDEX_DROP_SQL) {
                log::warn!("Failed to reset derived index: {}", error);
                return None;
            }
        }
        Err(error) => {
            log::warn!("Cannot read derived index metadata: {}", error);
            return None;
        }
        _ => {}
    }
    if let Err(error) = conn.execute_batch(INDEX_SCHEMA_SQL) {
        log::warn!("Failed to initialise derived index schema: {}", error);
        return None;
    }
    if let Err(error) = conn.execute(
        "INSERT OR IGNORE INTO index_meta(key, value) VALUES ('schema_version', ?1)",
        params![INDEX_SCHEMA_VERSION],
    ) {
        log::warn!("Failed to stamp derived index version: {}", error);
        return None;
    }
    let _ = conn.execute(
        "INSERT OR IGNORE INTO index_meta(key, value) VALUES ('vocab_state', 'dirty')",
        [],
    );
    // Ensure the handle is writable before reporting the sidecar as ready.
    if let Err(error) = conn.execute_batch("BEGIN IMMEDIATE; ROLLBACK;") {
        log::warn!("Derived index is not writable: {}", error);
        return None;
    }
    Some(conn)
}

/// Open the durable write overlay. This database holds user-created/edited
/// records and tombstones, so it is never dropped on a schema mismatch.
pub(super) fn open_sidecar_delta(dir: &Path) -> Option<Connection> {
    let path = dir.join(DELTA_FILE_NAME);
    let conn = Connection::open(&path).ok()?;
    if let Err(error) = configure_sidecar(&conn, "delta") {
        log::warn!("Delta overlay unavailable: {}", error);
        return None;
    }
    match existing_schema_version(&conn, "delta_meta") {
        Ok(Some(version)) if version != DELTA_SCHEMA_VERSION => {
            log::warn!(
                "Delta overlay schema {} != {}; overlay disabled to protect edits",
                version,
                DELTA_SCHEMA_VERSION
            );
            return None;
        }
        Err(error) => {
            log::warn!("Cannot read delta overlay metadata: {}", error);
            return None;
        }
        _ => {}
    }
    if let Err(error) = conn.execute_batch(DELTA_SCHEMA_SQL) {
        log::warn!("Failed to initialise delta overlay schema: {}", error);
        return None;
    }
    if let Err(error) = conn.execute(
        "INSERT OR IGNORE INTO delta_meta(key, value) VALUES ('schema_version', ?1)",
        params![DELTA_SCHEMA_VERSION],
    ) {
        log::warn!("Failed to stamp delta overlay version: {}", error);
        return None;
    }
    Some(conn)
}

/// Upsert a value in `index_meta`. Accepts `&Connection` (or `&Transaction`
/// via deref) so callers can run it inside a transaction.
pub(super) fn set_index_meta_conn(conn: &Connection, key: &str, value: &str) -> Result<()> {
    conn.execute(
        "INSERT INTO index_meta(key, value) VALUES (?1, ?2)
         ON CONFLICT(key) DO UPDATE SET value = excluded.value",
        params![key, value],
    )?;
    Ok(())
}
