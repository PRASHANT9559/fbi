//! Word-level full-text search with prefix and vocabulary-fuzzy expansion.

use anyhow::{anyhow, Result};
use rusqlite::params;
use std::collections::HashSet;

use super::delta::delta_record_json;
use super::gid::{decode_gid, encode_gid};
use super::keys::{search_result_from_record, searchable_text_from_record};
use super::search_support::{
    build_fuzzy_fts_query, prefix_fts_query, run_index_fts, search_tokens, vocab_ready_on_conn,
};
use super::types::SearchResult;
use super::DatabaseManager;

impl DatabaseManager {
    /// Word-level full-text search with typo tolerance.
    ///
    /// Ready shards are queried through the derived word FTS5 index
    /// (`unicode61`, rowid = gid) with a vocabulary-trigram fuzzy expansion
    /// when exact prefix matches are scarce. Shards not yet indexed are scanned
    /// through their legacy per-shard FTS so no shard is skipped, and active
    /// delta overlay records are matched last.
    pub fn fts5_search(&self, query: &str, limit: usize) -> Result<Vec<SearchResult>> {
        let query = query.trim();
        if query.is_empty() {
            return Ok(Vec::new());
        }
        let tokens = search_tokens(query);
        if tokens.is_empty() {
            return Ok(Vec::new());
        }
        let limit = limit.clamp(1, 500);
        let (ready_entries, mut pending_entries) = self.indexed_and_pending_shards();
        let mut scored: Vec<(f64, SearchResult)> = Vec::new();

        // 1. Derived word-FTS index for ready shards.
        if !ready_entries.is_empty() {
            if let Some(index) = self.index.as_ref() {
                let ready_set: HashSet<u32> =
                    ready_entries.iter().map(|(_, e)| e.shard_no).collect();
                let fetch_limit = limit
                    .saturating_mul(8)
                    .saturating_add(200)
                    .min(5000) as i64;
                let exact_query = prefix_fts_query(&tokens);
                let query_result: Result<Vec<(i64, f64)>> = (|| -> Result<Vec<(i64, f64)>> {
                    let conn = index
                        .lock()
                        .map_err(|e| anyhow!("Index lock poisoned: {}", e))?;
                    let mut hits: Vec<(i64, f64)> = Vec::new();
                    let mut hit_seen: HashSet<i64> = HashSet::new();
                    if let Some(q) = exact_query.as_ref() {
                        run_index_fts(
                            &conn,
                            q,
                            fetch_limit,
                            &ready_set,
                            &mut hits,
                            &mut hit_seen,
                        )?;
                    }
                    if hits.len() < limit && vocab_ready_on_conn(&conn)? {
                        if let Some(fuzzy_q) = build_fuzzy_fts_query(&conn, &tokens)? {
                            if Some(&fuzzy_q) != exact_query.as_ref() {
                                let mut fuzzy_hits: Vec<(i64, f64)> = Vec::new();
                                let mut fuzzy_seen: HashSet<i64> = HashSet::new();
                                run_index_fts(
                                    &conn,
                                    &fuzzy_q,
                                    fetch_limit,
                                    &ready_set,
                                    &mut fuzzy_hits,
                                    &mut fuzzy_seen,
                                )?;
                                for (gid, score) in fuzzy_hits {
                                    if hit_seen.insert(gid) {
                                        hits.push((gid, score));
                                    }
                                }
                            }
                        }
                    }
                    Ok(hits)
                })();
                match query_result {
                    Ok(mut hits) => {
                        hits.sort_by(|a, b| {
                            a.1.partial_cmp(&b.1)
                                .unwrap_or(std::cmp::Ordering::Equal)
                        });
                        let mut hydrated = 0usize;
                        for (gid, score) in hits {
                            if hydrated >= limit {
                                break;
                            }
                            if self.delta_has_gid(gid)? {
                                // Edited or tombstoned in the overlay: let the
                                // delta pass decide using the effective record.
                                continue;
                            }
                            let Some((shard_no, local_uid)) = decode_gid(gid) else {
                                continue;
                            };
                            let Some(shard_index) = self.shard_index_of(shard_no) else {
                                continue;
                            };
                            if let Some(record) = self.load_record(shard_index, local_uid)? {
                                scored.push((score, search_result_from_record(&record, gid)));
                                hydrated += 1;
                            }
                        }
                    }
                    Err(error) => {
                        // A corrupt derived index must not hide records: fall
                        // back to scanning every shard through its legacy FTS.
                        log::warn!(
                            "Derived index text lookup failed ({}); falling back to shard scan",
                            error
                        );
                        pending_entries = self.shard_entries();
                    }
                }
            }
        }

        // 2. Legacy per-shard FTS scan for shards not yet covered by the index.
        let escaped = query.replace('"', "\"\"");
        let fts_query = format!("\"{}\"", escaped);
        let limit_i64 = limit as i64;
        for (index, entry) in &pending_entries {
            let shard_no = entry.shard_no;
            let shard_rows: Vec<(f64, SearchResult)> = self.with_shard(*index, |conn| {
                let mut stmt = conn.prepare(
                    "SELECT m.user_uid, m.full_name, m.primary_mobile, m.alt_mobile, m.telecom_operator,
                            m.village_city, m.state, m.pincode, m.father_name, m.pan_number, m.aadhaar_id,
                            bm25(records_fts) AS relevance
                     FROM records_fts
                     JOIN indian_user_master m ON m.user_uid = records_fts.rowid
                     WHERE records_fts MATCH ?1
                       AND COALESCE(m.is_deleted, 0) = 0
                     ORDER BY bm25(records_fts)
                     LIMIT ?2",
                )?;
                let rows = stmt.query_map(params![fts_query, limit_i64], |row| {
                    Ok((
                        row.get::<_, f64>(11)?,
                        SearchResult {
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
                        },
                    ))
                })?;
                let mut out = Vec::new();
                for row in rows {
                    out.push(row?);
                }
                Ok(out)
            })?;
            for (score, mut result) in shard_rows {
                let gid = encode_gid(shard_no, result.user_uid);
                if self.delta_has_gid(gid)? {
                    continue;
                }
                result.gid = gid;
                result.shard_no = shard_no;
                scored.push((score, result));
            }
        }

        // 3. Delta overlay active records (new/edited). Delta is intentionally
        // small and compacted PC-side; matching here keeps the overlay exact.
        if self.delta.is_some() {
            let active = self.delta_active_records()?;
            for row in active {
                let record = delta_record_json(&row);
                let haystack = searchable_text_from_record(&record).to_lowercase();
                if tokens.iter().all(|token| haystack.contains(token)) {
                    scored.push((-1.0e9, search_result_from_record(&record, row.gid)));
                }
            }
        }

        // bm25 is negative: smaller value = better match.
        scored.sort_by(|a, b| {
            a.0.partial_cmp(&b.0)
                .unwrap_or(std::cmp::Ordering::Equal)
        });
        let mut seen: HashSet<i64> = HashSet::new();
        let mut results = Vec::with_capacity(limit);
        for (_, result) in scored {
            // Deduplicate by global id: two shards may both have a local uid 1
            // for different records, and both must survive.
            if seen.insert(result.gid) {
                results.push(result);
                if results.len() >= limit {
                    break;
                }
            }
        }
        Ok(results)
    }
}
