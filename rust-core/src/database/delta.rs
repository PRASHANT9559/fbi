//! Durable delta overlay (`fbi_delta.db`): new/edited records and tombstones.
//!
//! The overlay stores the full canonical JSON of each effective record plus
//! refreshed exact keys. Base shards are never written by the engine.

use anyhow::{Result, anyhow};
use rusqlite::{params, Connection, OptionalExtension, Row};
use serde_json::{json, Map, Value};
use std::sync::MutexGuard;

use super::keys::{normalize_exact_key, value_strings, EXACT_KEY_FIELDS};
use super::DatabaseManager;

#[derive(Debug, Clone)]
pub(super) struct DeltaRow {
    pub(super) gid: i64,
    pub(super) shard_no: u32,
    pub(super) local_uid: i64,
    pub(super) payload: String,
    pub(super) record_version: i64,
    pub(super) is_deleted: bool,
    pub(super) origin: String,
    pub(super) had_base: bool,
    pub(super) updated_at: String,
}

const DELTA_COLUMNS: &str =
    "gid, shard_no, local_uid, payload, record_version, is_deleted, origin, had_base, updated_at";

fn delta_row_from_sql(row: &Row<'_>) -> rusqlite::Result<DeltaRow> {
    Ok(DeltaRow {
        gid: row.get(0)?,
        shard_no: row.get::<_, i64>(1)? as u32,
        local_uid: row.get(2)?,
        payload: row.get(3)?,
        record_version: row.get(4)?,
        is_deleted: row.get::<_, i64>(5)? != 0,
        origin: row.get(6)?,
        had_base: row.get::<_, i64>(7)? != 0,
        updated_at: row.get(8)?,
    })
}

/// Materialise a delta row into the effective record JSON.
pub(super) fn delta_record_json(row: &DeltaRow) -> Value {
    let mut value =
        serde_json::from_str::<Value>(&row.payload).unwrap_or_else(|_| json!({}));
    if !value.is_object() {
        value = json!({});
    }
    if let Some(obj) = value.as_object_mut() {
        obj.insert("gid".to_string(), json!(row.gid));
        obj.insert("shard_no".to_string(), json!(row.shard_no));
        obj.insert("user_uid".to_string(), json!(row.local_uid));
        obj.insert("record_version".to_string(), json!(row.record_version));
        obj.insert("updated_at".to_string(), json!(row.updated_at));
        obj.insert("is_deleted".to_string(), json!(if row.is_deleted { 1 } else { 0 }));
    }
    value
}

impl DatabaseManager {
    fn lock_delta(&self) -> Result<MutexGuard<'_, Connection>> {
        let delta = self
            .delta
            .as_ref()
            .ok_or_else(|| anyhow!("Delta overlay database is unavailable"))?;
        delta
            .lock()
            .map_err(|e| anyhow!("Delta lock poisoned: {}", e))
    }

    pub(super) fn delta_now(&self) -> Result<String> {
        let conn = self.lock_delta()?;
        let now: String = conn.query_row("SELECT CURRENT_TIMESTAMP", [], |row| row.get(0))?;
        Ok(now)
    }

    pub(super) fn delta_fetch_gid(&self, gid: i64) -> Result<Option<DeltaRow>> {
        let Some(delta) = self.delta.as_ref() else {
            return Ok(None);
        };
        let conn = delta
            .lock()
            .map_err(|e| anyhow!("Delta lock poisoned: {}", e))?;
        let sql = format!("SELECT {} FROM delta_records WHERE gid = ?1", DELTA_COLUMNS);
        let row = conn
            .query_row(&sql, params![gid], delta_row_from_sql)
            .optional()?;
        Ok(row)
    }

    /// True when the overlay shadows `gid` (edited or tombstoned). Base hits
    /// for shadowed gids are suppressed so the effective version wins.
    pub(super) fn delta_has_gid(&self, gid: i64) -> Result<bool> {
        let Some(delta) = self.delta.as_ref() else {
            return Ok(false);
        };
        let conn = delta
            .lock()
            .map_err(|e| anyhow!("Delta lock poisoned: {}", e))?;
        let found: Option<i64> = conn
            .query_row(
                "SELECT 1 FROM delta_records WHERE gid = ?1",
                params![gid],
                |row| row.get(0),
            )
            .optional()?;
        Ok(found.is_some())
    }

    pub(super) fn delta_active_records(&self) -> Result<Vec<DeltaRow>> {
        let Some(delta) = self.delta.as_ref() else {
            return Ok(Vec::new());
        };
        let conn = delta
            .lock()
            .map_err(|e| anyhow!("Delta lock poisoned: {}", e))?;
        let sql = format!(
            "SELECT {} FROM delta_records WHERE is_deleted = 0 ORDER BY gid",
            DELTA_COLUMNS
        );
        let mut stmt = conn.prepare(&sql)?;
        let rows = stmt.query_map([], delta_row_from_sql)?;
        let mut out = Vec::new();
        for row in rows {
            out.push(row?);
        }
        Ok(out)
    }

    /// Insert/replace an overlay row and refresh its exact keys atomically.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn upsert_delta_record(
        &self,
        gid: i64,
        shard_no: u32,
        local_uid: i64,
        canonical: &Map<String, Value>,
        is_deleted: bool,
        origin: &str,
        had_base: bool,
        now: &str,
    ) -> Result<()> {
        let payload = if is_deleted {
            "{}".to_string()
        } else {
            serde_json::to_string(&Value::Object(canonical.clone()))?
        };
        let record_version = canonical
            .get("record_version")
            .and_then(|value| value.as_i64())
            .unwrap_or(1);
        let mut conn = self.lock_delta()?;
        let tx = conn.transaction()?;
        tx.execute(
            "INSERT INTO delta_records
                (gid, shard_no, local_uid, payload, record_version, is_deleted, origin, had_base, updated_at)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
             ON CONFLICT(gid) DO UPDATE SET
                shard_no = excluded.shard_no,
                local_uid = excluded.local_uid,
                payload = excluded.payload,
                record_version = excluded.record_version,
                is_deleted = excluded.is_deleted,
                origin = excluded.origin,
                had_base = excluded.had_base,
                updated_at = excluded.updated_at",
            params![
                gid,
                shard_no as i64,
                local_uid,
                payload,
                record_version,
                if is_deleted { 1i64 } else { 0i64 },
                origin,
                if had_base { 1i64 } else { 0i64 },
                now
            ],
        )?;
        tx.execute(
            "DELETE FROM delta_exact_keys WHERE gid = ?1",
            params![gid],
        )?;
        if !is_deleted {
            for (kind, columns) in EXACT_KEY_FIELDS {
                for column in *columns {
                    let Some(value) = canonical.get(*column) else {
                        continue;
                    };
                    for raw in value_strings(value) {
                        let Some(key) = normalize_exact_key(*kind, &raw) else {
                            continue;
                        };
                        tx.execute(
                            "INSERT OR IGNORE INTO delta_exact_keys(key, kind, gid)
                             VALUES (?1, ?2, ?3)",
                            params![key, *kind, gid],
                        )?;
                    }
                }
            }
        }
        tx.commit()?;
        Ok(())
    }
}
