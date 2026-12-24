//! Resumable derived-index build, status reporting and full reset.
//!
//! Building runs in committed batches of `INDEX_BUILD_BATCH_ROWS` rows, with a
//! persisted `build_last_uid` cursor and range statistics per shard. A time
//! budget lets callers build incrementally on mobile without blocking.

use anyhow::{anyhow, Result};
use rusqlite::{params, Connection, OptionalExtension};
use serde_json::{json, Value};
use std::time::{Duration, Instant};

use super::gid::encode_gid;
use super::index_rows::{fetch_index_rows, IndexRow};
use super::keys::{normalize_exact_key, split_multi_values, EXACT_KEY_FIELDS};
use super::manifest::delete_shard_index_rows;
use super::schema::set_index_meta_conn;
use super::{DatabaseManager, INDEX_BUILD_BATCH_ROWS, INDEX_SCHEMA_VERSION};


#[derive(Default)]
struct ShardBuildState {
    build_last_uid: i64,
    indexed_rows: i64,
    mobile_min: Option<i64>,
    mobile_max: Option<i64>,
    max_local_uid: Option<i64>,
}

fn read_manifest_state(
    conn: &Connection,
    shard_no: u32,
) -> Result<Option<(String, ShardBuildState)>> {
    let row = conn
        .query_row(
            "SELECT state, build_last_uid, indexed_rows, mobile_min, mobile_max, max_local_uid
             FROM shard_manifest WHERE shard_no = ?1",
            params![shard_no as i64],
            |row| {
                Ok((
                    row.get::<_, String>(0)?,
                    ShardBuildState {
                        build_last_uid: row.get(1)?,
                        indexed_rows: row.get(2)?,
                        mobile_min: row.get(3)?,
                        mobile_max: row.get(4)?,
                        max_local_uid: row.get(5)?,
                    },
                ))
            },
        )
        .optional()?;
    Ok(row)
}

fn persist_index_batch(
    conn: &mut Connection,
    shard_no: u32,
    rows: &[IndexRow],
    state: &mut ShardBuildState,
    done: bool,
) -> Result<()> {
    let tx = conn.transaction()?;
    for row in rows {
        let gid = encode_gid(shard_no, row.local_uid);
        if row.is_deleted {
            tx.execute("DELETE FROM record_fts WHERE rowid = ?1", params![gid])?;
            tx.execute("DELETE FROM exact_keys WHERE gid = ?1", params![gid])?;
        } else {
            tx.execute(
                "INSERT INTO record_fts(rowid, search_text) VALUES (?1, ?2)",
                params![gid, row.search_text],
            )?;
            for (kind, columns) in EXACT_KEY_FIELDS {
                for column in *columns {
                    let Some(raw) = row.field(column) else {
                        continue;
                    };
                    for part in split_multi_values(raw) {
                        let Some(key) = normalize_exact_key(*kind, part) else {
                            continue;
                        };
                        tx.execute(
                            "INSERT OR IGNORE INTO exact_keys(key, kind, gid, shard_no, local_uid)
                             VALUES (?1, ?2, ?3, ?4, ?5)",
                            params![key, *kind, gid, shard_no as i64, row.local_uid],
                        )?;
                    }
                }
            }
            for column in ["primary_mobile", "alt_mobile", "whatsapp_number"] {
                let Some(raw) = row.field(column) else {
                    continue;
                };
                for part in split_multi_values(raw) {
                    let Some(key) = normalize_exact_key("mobile", part) else {
                        continue;
                    };
                    let Ok(digits) = key.parse::<i64>() else {
                        continue;
                    };
                    state.mobile_min = Some(state.mobile_min.map_or(digits, |m| m.min(digits)));
                    state.mobile_max = Some(state.mobile_max.map_or(digits, |m| m.max(digits)));
                }
            }
            state.indexed_rows += 1;
        }
        state.build_last_uid = state.build_last_uid.max(row.local_uid);
        state.max_local_uid = Some(
            state
                .max_local_uid
                .map_or(row.local_uid, |m| m.max(row.local_uid)),
        );
    }
    let next_state = if done { "ready" } else { "building" };
    tx.execute(
        "UPDATE shard_manifest
         SET state = ?1, indexed_rows = ?2, build_last_uid = ?3, mobile_min = ?4,
             mobile_max = ?5, max_local_uid = ?6, updated_at = CURRENT_TIMESTAMP
         WHERE shard_no = ?7",
        params![
            next_state,
            state.indexed_rows,
            state.build_last_uid,
            state.mobile_min,
            state.mobile_max,
            state.max_local_uid,
            shard_no as i64
        ],
    )?;
    if done {
        set_index_meta_conn(&tx, "vocab_state", "dirty")?;
    }
    tx.commit()?;
    Ok(())
}

impl DatabaseManager {
    /// Build/continue the derived index for up to `max_ms` milliseconds
    /// (`0` = no time limit). Each shard is resumable via persisted cursor.
    pub fn build_index(&self, max_ms: u64) -> Result<String> {
        if self.index.is_none() {
            return Ok(self.index_status().to_string());
        }
        self.sync_manifest()?;
        let started = Instant::now();
        let budget = if max_ms == 0 {
            None
        } else {
            Some(Duration::from_millis(max_ms))
        };
        let batch_size = INDEX_BUILD_BATCH_ROWS as i64;
        let index = self
            .index
            .as_ref()
            .ok_or_else(|| anyhow!("Derived index is unavailable"))?;

        for (shard_index, entry) in self.shard_entries() {
            if let Some(limit) = budget {
                if started.elapsed() >= limit {
                    break;
                }
            }
            let shard_no = entry.shard_no;
            let manifest = {
                let conn = index
                    .lock()
                    .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                read_manifest_state(&conn, shard_no)?
            };
            let Some((state_name, mut state)) = manifest else {
                continue;
            };
            if state_name == "ready" {
                continue;
            }
            if state_name == "pending" {
                let mut conn = index
                    .lock()
                    .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                let tx = conn.transaction()?;
                delete_shard_index_rows(&tx, shard_no)?;
                tx.execute(
                    "UPDATE shard_manifest
                     SET state = 'building', indexed_rows = 0, build_last_uid = 0,
                         mobile_min = NULL, mobile_max = NULL, max_local_uid = NULL,
                         updated_at = CURRENT_TIMESTAMP
                     WHERE shard_no = ?1",
                    params![shard_no as i64],
                )?;
                tx.commit()?;
                state = ShardBuildState::default();
            }

            loop {
                if let Some(limit) = budget {
                    if started.elapsed() >= limit {
                        break;
                    }
                }
                let rows =
                    self.with_shard(shard_index, |conn| {
                        fetch_index_rows(conn, state.build_last_uid, batch_size)
                    })?;
                let done = rows.len() < INDEX_BUILD_BATCH_ROWS;
                {
                    let mut conn = index
                        .lock()
                        .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                    persist_index_batch(&mut conn, shard_no, &rows, &mut state, done)?;
                }
                if done {
                    break;
                }
            }
        }

        let all_ready = {
            let conn = index
                .lock()
                .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
            let total: i64 = conn.query_row(
                "SELECT COUNT(*) FROM shard_manifest",
                [],
                |row| row.get(0),
            )?;
            let not_ready: i64 = conn.query_row(
                "SELECT COUNT(*) FROM shard_manifest WHERE state != 'ready'",
                [],
                |row| row.get(0),
            )?;
            total > 0 && not_ready == 0
        };
        if all_ready {
            let vocab_state: Option<String> = {
                let conn = index
                    .lock()
                    .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                conn.query_row(
                    "SELECT value FROM index_meta WHERE key = 'vocab_state'",
                    [],
                    |row| row.get(0),
                )
                .optional()?
            };
            if vocab_state.as_deref() != Some("ready") {
                let mut conn = index
                    .lock()
                    .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                let tx = conn.transaction()?;
                tx.execute("DELETE FROM vocab", [])?;
                tx.execute(
                    "INSERT INTO vocab(term, doc_count)
                     SELECT term, COUNT(*) FROM fts_vocab WHERE doc > 0 GROUP BY term",
                    [],
                )?;
                tx.execute("INSERT INTO vocab_fts(vocab_fts) VALUES('rebuild')", [])?;
                set_index_meta_conn(&tx, "vocab_state", "ready")?;
                tx.commit()?;
            }
        }
        Ok(self.index_status().to_string())
    }

    /// JSON status snapshot of the derived index and delta overlay.
    pub fn index_status(&self) -> Value {
        let mut manifest_shards = 0usize;
        let mut ready = 0usize;
        let mut building = 0usize;
        let mut pending = 0usize;
        let mut indexed_rows: i64 = 0;
        let mut vocab_state = "unavailable".to_string();
        if let Some(index) = self.index.as_ref() {
            if let Ok(conn) = index.lock() {
                vocab_state = conn
                    .query_row(
                        "SELECT value FROM index_meta WHERE key = 'vocab_state'",
                        [],
                        |row| row.get::<_, String>(0),
                    )
                    .unwrap_or_else(|_| "dirty".to_string());
                if let Ok(mut stmt) =
                    conn.prepare("SELECT state, indexed_rows FROM shard_manifest")
                {
                    if let Ok(rows) = stmt.query_map([], |row| {
                        Ok((row.get::<_, String>(0)?, row.get::<_, i64>(1)?))
                    }) {
                        for row in rows.flatten() {
                            manifest_shards += 1;
                            match row.0.as_str() {
                                "ready" => ready += 1,
                                "building" => building += 1,
                                _ => pending += 1,
                            }
                            indexed_rows += row.1;
                        }
                    }
                }
            }
        }
        let mut delta_records: i64 = 0;
        let mut delta_tombstones: i64 = 0;
        if let Some(delta) = self.delta.as_ref() {
            if let Ok(conn) = delta.lock() {
                delta_records = conn
                    .query_row("SELECT COUNT(*) FROM delta_records", [], |row| row.get(0))
                    .unwrap_or(0);
                delta_tombstones = conn
                    .query_row(
                        "SELECT COUNT(*) FROM delta_records WHERE is_deleted = 1",
                        [],
                        |row| row.get(0),
                    )
                    .unwrap_or(0);
            }
        }
        json!({
            "available": self.index.is_some(),
            "directory": self.ssd_path.clone(),
            "schema_version": INDEX_SCHEMA_VERSION,
            "shards_discovered": self.shard_count(),
            "shards_in_manifest": manifest_shards,
            "shards_ready": ready,
            "shards_building": building,
            "shards_pending": pending,
            "indexed_rows": indexed_rows,
            "vocab_state": vocab_state,
            "delta_available": self.delta.is_some(),
            "delta_records": delta_records,
            "delta_tombstones": delta_tombstones
        })
    }

    /// Discard all derived-index rows (rebuildable data only) and re-mark every
    /// shard pending. The base shards and delta overlay are untouched.
    pub fn reset_index(&self) -> Result<String> {
        if let Some(index) = self.index.as_ref() {
            let mut conn = index
                .lock()
                .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
            let tx = conn.transaction()?;
            tx.execute("DELETE FROM record_fts", [])?;
            tx.execute("DELETE FROM exact_keys", [])?;
            tx.execute("DELETE FROM vocab", [])?;
            tx.execute("INSERT INTO vocab_fts(vocab_fts) VALUES('rebuild')", [])?;
            tx.execute("DELETE FROM shard_manifest", [])?;
            set_index_meta_conn(&tx, "vocab_state", "dirty")?;
            tx.commit()?;
        }
        self.sync_manifest()?;
        Ok(self.index_status().to_string())
    }
}
