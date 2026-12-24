//! Shard manifest synchronisation and derived-index invalidation.

use anyhow::{Result, anyhow};
use rusqlite::{params, Connection, Transaction};
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::Path;
use std::time::UNIX_EPOCH;

use super::gid::ShardEntry;
use super::schema::set_index_meta_conn;
use super::DatabaseManager;

fn shard_gid_bounds(shard_no: u32) -> (i64, i64) {
    let low = (shard_no as i64) << 32;
    let high = ((shard_no as i64 + 1) << 32) - 1;
    (low, high)
}

/// Delete every derived-index row belonging to one shard.
pub(super) fn delete_shard_index_rows(conn: &Connection, shard_no: u32) -> Result<()> {
    let (low, high) = shard_gid_bounds(shard_no);
    conn.execute(
        "DELETE FROM record_fts WHERE rowid BETWEEN ?1 AND ?2",
        params![low, high],
    )?;
    conn.execute(
        "DELETE FROM exact_keys WHERE shard_no = ?1",
        params![shard_no as i64],
    )?;
    Ok(())
}

/// Invalidate one shard's derived rows and restart its build cursor.
pub(super) fn reset_shard_in_tx(tx: &Transaction, shard_no: u32) -> Result<()> {
    delete_shard_index_rows(tx, shard_no)?;
    tx.execute(
        "UPDATE shard_manifest
         SET state = 'pending',
             indexed_rows = 0,
             build_last_uid = 0,
             mobile_min = NULL,
             mobile_max = NULL,
             max_local_uid = NULL,
             updated_at = CURRENT_TIMESTAMP
         WHERE shard_no = ?1",
        params![shard_no as i64],
    )?;
    Ok(())
}

impl DatabaseManager {
    /// Partition discovered shards into those fully covered by the derived
    /// index and those still needing a base-shard scan. If the index is
    /// unavailable or its manifest cannot be read, everything is "pending" so
    /// searches fall back to the guaranteed-recall base path.
    pub(super) fn indexed_and_pending_shards(
        &self,
    ) -> (Vec<(usize, ShardEntry)>, Vec<(usize, ShardEntry)>) {
        let all = self.shard_entries();
        let Some(index) = self.index.as_ref() else {
            return (Vec::new(), all);
        };
        let mut ready: HashSet<u32> = HashSet::new();
        if let Ok(conn) = index.lock() {
            if let Ok(mut stmt) =
                conn.prepare("SELECT shard_no FROM shard_manifest WHERE state = 'ready'")
            {
                if let Ok(rows) = stmt.query_map([], |row| row.get::<_, i64>(0)) {
                    for row in rows.flatten() {
                        ready.insert(row as u32);
                    }
                }
            }
        }
        let mut ready_entries = Vec::new();
        let mut pending_entries = Vec::new();
        for (index, entry) in all {
            if ready.contains(&entry.shard_no) {
                ready_entries.push((index, entry));
            } else {
                pending_entries.push((index, entry));
            }
        }
        (ready_entries, pending_entries)
    }

    /// Sync the persisted shard manifest with the files currently on disk.
    /// Added/changed/removed shards invalidate their derived index rows; the
    /// base shard files themselves are never touched.
    pub(super) fn sync_manifest(&self) -> Result<()> {
        let entries: Vec<ShardEntry> = {
            let pool = self
                .pool
                .lock()
                .map_err(|e| anyhow!("Shard pool lock poisoned: {}", e))?;
            pool.entries.clone()
        };
        let Some(index) = self.index.as_ref() else {
            return Ok(());
        };
        let mut conn = index
            .lock()
            .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
        let tx = conn.transaction()?;

        let mut existing: HashMap<u32, (String, i64, i64, String)> = HashMap::new();
        {
            let mut stmt = tx.prepare(
                "SELECT shard_no, file_name, file_size, file_mtime_ns, state FROM shard_manifest",
            )?;
            let rows = stmt.query_map([], |row| {
                Ok((
                    row.get::<_, i64>(0)?,
                    row.get::<_, String>(1)?,
                    row.get::<_, i64>(2)?,
                    row.get::<_, i64>(3)?,
                    row.get::<_, String>(4)?,
                ))
            })?;
            for row in rows {
                let (shard_no, file_name, file_size, file_mtime_ns, state) = row?;
                existing.insert(
                    shard_no as u32,
                    (file_name, file_size, file_mtime_ns, state),
                );
            }
        }

        let mut discovered: HashSet<u32> = HashSet::new();
        let mut dirty = false;
        for entry in &entries {
            discovered.insert(entry.shard_no);
            let meta = fs::metadata(&entry.path)
                .map_err(|e| anyhow!("Cannot stat shard {}: {}", entry.path, e))?;
            let file_size = meta.len() as i64;
            let mtime_ns = meta
                .modified()
                .ok()
                .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
                .map(|d| d.as_nanos().min(i64::MAX as u128) as i64)
                .unwrap_or(0);
            let file_name = Path::new(&entry.path)
                .file_name()
                .and_then(|name| name.to_str())
                .unwrap_or("")
                .to_string();
            match existing.get(&entry.shard_no) {
                Some((name, size, mtime, _state))
                    if *name == file_name && *size == file_size && *mtime == mtime_ns => {}
                Some(_) => {
                    reset_shard_in_tx(&tx, entry.shard_no)?;
                    tx.execute(
                        "UPDATE shard_manifest
                         SET file_name = ?1, file_size = ?2, file_mtime_ns = ?3
                         WHERE shard_no = ?4",
                        params![
                            file_name,
                            file_size,
                            mtime_ns,
                            entry.shard_no as i64
                        ],
                    )?;
                    dirty = true;
                }
                None => {
                    tx.execute(
                        "INSERT INTO shard_manifest(shard_no, file_name, file_size, file_mtime_ns, state)
                         VALUES (?1, ?2, ?3, ?4, 'pending')",
                        params![
                            entry.shard_no as i64,
                            file_name,
                            file_size,
                            mtime_ns
                        ],
                    )?;
                    dirty = true;
                }
            }
        }

        let removed: Vec<u32> = existing
            .keys()
            .filter(|shard_no| !discovered.contains(shard_no))
            .copied()
            .collect();
        for shard_no in removed {
            delete_shard_index_rows(&tx, shard_no)?;
            tx.execute(
                "DELETE FROM shard_manifest WHERE shard_no = ?1",
                params![shard_no as i64],
            )?;
            dirty = true;
        }
        if dirty {
            set_index_meta_conn(&tx, "vocab_state", "dirty")?;
        }
        tx.commit()?;
        Ok(())
    }

    /// Candidate shards for a normalized mobile key. Shards with complete
    /// mobile range statistics exclude keys outside their [min, max] range;
    /// shards without statistics are always candidates (no recall gamble).
    /// Returns `None` when pruning is not possible (no index/non-numeric key).
    pub(super) fn manifest_mobile_candidate_shards(&self, key: &str) -> Option<HashSet<u32>> {
        let numeric: i64 = key.parse().ok()?;
        let index = self.index.as_ref()?;
        let conn = index.lock().ok()?;
        let mut stmt = conn
            .prepare("SELECT shard_no, mobile_min, mobile_max FROM shard_manifest")
            .ok()?;
        let rows = stmt
            .query_map([], |row| {
                Ok((
                    row.get::<_, i64>(0)?,
                    row.get::<_, Option<i64>>(1)?,
                    row.get::<_, Option<i64>>(2)?,
                ))
            })
            .ok()?;
        let mut candidates: HashSet<u32> = HashSet::new();
        let mut pruned_any = false;
        let mut total = 0usize;
        for row in rows {
            let (shard_no, min, max) = row.ok()?;
            total += 1;
            match (min, max) {
                (Some(min), Some(max)) if numeric < min || numeric > max => {
                    pruned_any = true;
                }
                _ => {
                    candidates.insert(shard_no as u32);
                }
            }
        }
        if total == 0 {
            return None;
        }
        if !pruned_any && candidates.is_empty() {
            return None;
        }
        Some(candidates)
    }
}
