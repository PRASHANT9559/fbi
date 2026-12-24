//! Reverse search (address/identifiers → persons) across index, shards, delta.

use anyhow::{anyhow, Result};
use rusqlite::params;
use std::collections::HashSet;

use super::delta::delta_record_json;
use super::gid::encode_gid;
use super::keys::{
    normalize_exact_key, push_unique_result, record_matches_reverse, reverse_exact_kind,
    reverse_haystack, search_result_from_record,
};
use super::types::SearchResult;
use super::DatabaseManager;

impl DatabaseManager {
    /// Reverse search — address/father/email/identifiers → ALL persons.
    ///
    /// Complete-looking identifiers (email, PAN, Aadhaar, GSTIN, IFSC, 6-digit
    /// pincode, vehicle RC) use exact B-tree keys in the derived index;
    /// partial/free-text fields keep the guaranteed-recall LIKE scan. The delta
    /// overlay is merged in both modes.
    pub fn reverse_search(&self, field: &str, value: &str) -> Result<Vec<SearchResult>> {
        let column = match field {
            "address" => "COALESCE(street_locality, '') || ' ' || COALESCE(village_city, '') || ' ' || COALESCE(district, '') || ' ' || COALESCE(state, '') || ' ' || COALESCE(pincode, '')",
            "father" => "COALESCE(father_name, '')",
            "email" => "COALESCE(primary_email, '') || ' ' || COALESCE(alt_email, '')",
            "aadhaar" => "COALESCE(aadhaar_id, '')",
            "pan" => "COALESCE(pan_number, '')",
            "gstin" => "COALESCE(gstin_number, '')",
            "vehicle" => "COALESCE(vehicle_rc_numbers, '')",
            "pincode" => "COALESCE(pincode, '')",
            "ifsc" => "COALESCE(ifsc_code, '')",
            "upi" => "COALESCE(upi_handles, '')",
            "ip" => "COALESCE(last_known_ip, '')",
            _ => return Err(anyhow!("Invalid reverse search field: {}", field)),
        };

        let needle = value.trim();
        if needle.is_empty() {
            return Ok(Vec::new());
        }
        let needle_lower = needle.to_lowercase();
        let pattern = format!("%{}%", needle);
        let limit = 500usize;
        let mut results: Vec<SearchResult> = Vec::new();
        let mut seen: HashSet<i64> = HashSet::new();
        let (ready_entries, pending_entries) = self.indexed_and_pending_shards();
        let exact_kind = reverse_exact_kind(field, needle);
        let mut scan_all_shards = true;

        if let (Some(kind), Some(index)) = (exact_kind, self.index.as_ref()) {
            if let Some(key) = normalize_exact_key(kind, needle) {
                let ready_set: HashSet<u32> =
                    ready_entries.iter().map(|(_, e)| e.shard_no).collect();
                let lookup: Result<Vec<i64>> = (|| {
                    let conn = index
                        .lock()
                        .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                    let mut stmt = conn.prepare(
                        "SELECT gid, shard_no FROM exact_keys
                         WHERE kind = ?1 AND key = ?2
                         LIMIT 1000",
                    )?;
                    let rows = stmt.query_map(params![kind, key], |row| {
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
                        scan_all_shards = false;
                        for gid in candidates {
                            if results.len() >= limit {
                                break;
                            }
                            if seen.contains(&gid) {
                                continue;
                            }
                            if let Some(record) = self.get_record_by_gid(gid)? {
                                if record_matches_reverse(
                                    &record,
                                    field,
                                    &needle_lower,
                                    Some((kind, key.as_str())),
                                ) {
                                    push_unique_result(
                                        &mut results,
                                        &mut seen,
                                        search_result_from_record(&record, gid),
                                    );
                                }
                            }
                        }
                        // Shards not yet indexed: candidate prefilter with LIKE,
                        // then hydrate and apply the same exact verification.
                        for (index, entry) in &pending_entries {
                            if results.len() >= limit {
                                break;
                            }
                            let shard_no = entry.shard_no;
                            let uids: Vec<i64> = self.with_shard(*index, |conn| {
                                let sql = format!(
                                    "SELECT user_uid FROM indian_user_master
                                     WHERE ({}) LIKE ?1
                                       AND COALESCE(is_deleted, 0) = 0
                                     LIMIT 100",
                                    column
                                );
                                let mut stmt = conn.prepare(&sql)?;
                                let rows = stmt
                                    .query_map(params![pattern], |row| row.get::<_, i64>(0))?;
                                let mut out = Vec::new();
                                for row in rows {
                                    out.push(row?);
                                }
                                Ok(out)
                            })?;
                            for uid in uids {
                                if results.len() >= limit {
                                    break;
                                }
                                let gid = encode_gid(shard_no, uid);
                                if self.delta_has_gid(gid)? || seen.contains(&gid) {
                                    continue;
                                }
                                if let Some(record) = self.load_record(*index, uid)? {
                                    if record_matches_reverse(
                                        &record,
                                        field,
                                        &needle_lower,
                                        Some((kind, key.as_str())),
                                    ) {
                                        push_unique_result(
                                            &mut results,
                                            &mut seen,
                                            search_result_from_record(&record, gid),
                                        );
                                    }
                                }
                            }
                        }
                    }
                    Err(error) => {
                        log::warn!(
                            "Derived index reverse lookup failed ({}); falling back to shard scan",
                            error
                        );
                        scan_all_shards = true;
                    }
                }
            }
        }

        if scan_all_shards {
            results.clear();
            seen.clear();
            for (index, entry) in self.shard_entries() {
                if results.len() >= limit {
                    break;
                }
                let shard_no = entry.shard_no;
                let rows: Vec<SearchResult> = self.with_shard(index, |conn| {
                    let sql = format!(
                        "SELECT user_uid, full_name, primary_mobile, alt_mobile, telecom_operator,
                                village_city, state, pincode, father_name, pan_number, aadhaar_id
                         FROM indian_user_master
                         WHERE ({}) LIKE ?1
                           AND COALESCE(is_deleted, 0) = 0
                         LIMIT 100",
                        column
                    );
                    let mut stmt = conn.prepare(&sql)?;
                    let rows = stmt.query_map(params![pattern], |row| {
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
                    if results.len() >= limit {
                        break;
                    }
                    let gid = encode_gid(shard_no, row.user_uid);
                    if self.delta_has_gid(gid)? {
                        continue;
                    }
                    row.gid = gid;
                    row.shard_no = shard_no;
                    push_unique_result(&mut results, &mut seen, row);
                }
            }
        }

        // Delta overlay active records.
        if self.delta.is_some() {
            let active = self.delta_active_records()?;
            for row in active {
                if results.len() >= limit {
                    break;
                }
                let record = delta_record_json(&row);
                let matched = if scan_all_shards {
                    reverse_haystack(&record, field)
                        .to_lowercase()
                        .contains(&needle_lower)
                } else {
                    let kind = exact_kind.unwrap_or("");
                    let key = normalize_exact_key(kind, needle).unwrap_or_default();
                    record_matches_reverse(&record, field, &needle_lower, Some((kind, key.as_str())))
                };
                if matched {
                    push_unique_result(
                        &mut results,
                        &mut seen,
                        search_result_from_record(&record, row.gid),
                    );
                }
            }
        }

        Ok(results)
    }
}
