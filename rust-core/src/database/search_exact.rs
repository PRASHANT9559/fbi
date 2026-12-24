//! Exact mobile/WhatsApp search through derived index, base shards and delta.

use anyhow::{anyhow, Result};
use rusqlite::params;
use std::collections::HashSet;

use super::delta::delta_record_json;
use super::gid::encode_gid;
use super::keys::{
    normalize_exact_key, phone_query_variants, push_unique_result, record_matches_mobile,
    search_result_from_record,
};
use super::types::SearchResult;
use super::DatabaseManager;

impl DatabaseManager {
    /// Exact search by primary mobile, alternate mobile, or WhatsApp number.
    ///
    /// Routing order:
    ///  1. `exact_keys` in the derived index (ready shards), hydrated and
    ///     verified per record;
    ///  2. base shard indexed lookups for shards not yet covered by the index
    ///     (range-pruned from manifest statistics when available, otherwise
    ///     all candidate shards are scanned — never a recall gamble);
    ///  3. delta overlay exact keys (new/edited records), with tombstones and
    ///     overridden base rows suppressed.
    pub fn search_by_mobile(&self, mobile: &str) -> Result<Vec<SearchResult>> {
        let raw = mobile.trim();
        if raw.is_empty() {
            return Ok(Vec::new());
        }
        let key_opt = normalize_exact_key("mobile", raw);
        let key = match key_opt.as_deref() {
            Some(key) => key,
            None => return Ok(Vec::new()),
        };

        let mut results: Vec<SearchResult> = Vec::new();
        let mut seen: HashSet<i64> = HashSet::new();
        let (ready_entries, _pending_entries) = self.indexed_and_pending_shards();
        let mut covered: HashSet<u32> = HashSet::new();

        // 1. Derived index exact-key lookup over ready shards.
        if !ready_entries.is_empty() {
            if let Some(index) = self.index.as_ref() {
                let ready_set: HashSet<u32> =
                    ready_entries.iter().map(|(_, e)| e.shard_no).collect();
                let lookup: Result<Vec<i64>> = (|| {
                    let conn = index
                        .lock()
                        .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                    let mut stmt = conn.prepare(
                        "SELECT gid, shard_no FROM exact_keys
                         WHERE kind = 'mobile' AND key = ?1
                         LIMIT 500",
                    )?;
                    let rows = stmt.query_map(params![key], |row| {
                        Ok((row.get::<_, i64>(0)?, row.get::<_, i64>(1)?))
                    })?;
                    let mut out = Vec::new();
                    for row in rows {
                        let (gid, shard_no) = row?;
                        if ready_set.contains(&(shard_no as u32)) {
                            out.push(gid);
                        }
                    }
                    Ok(out)
                })();
                match lookup {
                    Ok(candidates) => {
                        covered.extend(ready_set.iter().copied());
                        for gid in candidates {
                            if seen.contains(&gid) {
                                continue;
                            }
                            if let Some(record) = self.get_record_by_gid(gid)? {
                                if record_matches_mobile(&record, key) {
                                    push_unique_result(
                                        &mut results,
                                        &mut seen,
                                        search_result_from_record(&record, gid),
                                    );
                                }
                            }
                        }
                    }
                    Err(error) => {
                        // Corrupt/unreadable derived index rows must not cause
                        // missed records: fall through to the base scan.
                        log::warn!(
                            "Derived index mobile lookup failed ({}); falling back to shard scan",
                            error
                        );
                    }
                }
            }
        }

        // 2. Base scan for shards not covered by the derived index lookup.
        let range_candidates = self.manifest_mobile_candidate_shards(key);
        let variants = phone_query_variants(raw);
        for (index, entry) in self.shard_entries() {
            if covered.contains(&entry.shard_no) {
                continue;
            }
            if let Some(candidates) = range_candidates.as_ref() {
                if !candidates.contains(&entry.shard_no) {
                    continue;
                }
            }
            let shard_no = entry.shard_no;
            let mut local_seen: HashSet<i64> = HashSet::new();
            for variant in &variants {
                let rows: Vec<SearchResult> = self.with_shard(index, |conn| {
                    // One indexed lookup per column (UNION) instead of a
                    // three-way OR so SQLite can use every B-tree index and
                    // never falls back to a full table scan.
                    let mut stmt = conn.prepare(
                        "SELECT user_uid, full_name, primary_mobile, alt_mobile, telecom_operator,
                                village_city, state, pincode, father_name, pan_number, aadhaar_id
                         FROM indian_user_master
                         WHERE user_uid IN (
                             SELECT user_uid FROM indian_user_master WHERE primary_mobile = ?1
                             UNION
                             SELECT user_uid FROM indian_user_master WHERE alt_mobile = ?1
                             UNION
                             SELECT user_uid FROM indian_user_master WHERE whatsapp_number = ?1
                         )
                           AND COALESCE(is_deleted, 0) = 0
                         LIMIT 50",
                    )?;
                    let rows = stmt.query_map(params![variant], |row| {
                        Ok(SearchResult {
                            user_uid: row.get(0)?,
                            gid: 0,
                            shard_no: 0,
                            full_name: row.get(1)?,
                            primary_mobile: row.get(2)?,
                            alt_mobile: row.get(3)?,
                            telecom_operator: row.get(4)?,
                            village_city: row.get(5)?,
                            state: row.get(6)?,
                            pincode: row.get(7)?,
                            father_name: row.get(8)?,
                            pan_number: row.get(9)?,
                            aadhaar_id: row.get(10)?,
                            zstd_payload: None,
                        })
                    })?;
                    let mut out = Vec::new();
                    for row in rows {
                        out.push(row?);
                    }
                    Ok(out)
                })?;
                for mut row in rows {
                    if !local_seen.insert(row.user_uid) {
                        continue;
                    }
                    let gid = encode_gid(shard_no, row.user_uid);
                    if self.delta_has_gid(gid)? {
                        // Overridden or tombstoned in the overlay; the delta
                        // pass below adds the effective version when active.
                        continue;
                    }
                    row.gid = gid;
                    row.shard_no = shard_no;
                    push_unique_result(&mut results, &mut seen, row);
                }
            }
        }

        // 3. Delta overlay exact-key hits (new and edited active records).
        if let Some(delta) = self.delta.as_ref() {
            let gids: Vec<i64> = {
                let conn = delta
                    .lock()
                    .map_err(|e| anyhow!("Delta lock poisoned: {}", e))?;
                let mut stmt = conn.prepare(
                    "SELECT gid FROM delta_exact_keys
                     WHERE kind = 'mobile' AND key = ?1
                     LIMIT 500",
                )?;
                let rows = stmt.query_map(params![key], |row| row.get::<_, i64>(0))?;
                let mut out = Vec::new();
                for row in rows {
                    out.push(row?);
                }
                out
            };
            for gid in gids {
                if let Some(row) = self.delta_fetch_gid(gid)? {
                    if row.is_deleted {
                        continue;
                    }
                    let record = delta_record_json(&row);
                    if record_matches_mobile(&record, key) {
                        push_unique_result(
                            &mut results,
                            &mut seen,
                            search_result_from_record(&record, gid),
                        );
                    }
                }
            }
        }

        results.sort_by_key(|r| r.gid);
        results.truncate(500);
        Ok(results)
    }
}
