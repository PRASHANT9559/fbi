//! Search Engine — REAL FTS5 / exact / reverse / fuzzy search.
//!
//! Every result is read from the SQLite shards through DatabaseManager.
//! Response times are measured with a monotonic Instant, never hard-coded.

use crate::database::{DatabaseManager, SearchResult};
use anyhow::{Result, anyhow};
use serde_json::{Value, json};
use std::time::Instant;

pub struct SearchEngine;

/// Phone-like digit queries (10-12 digits) take the exact mobile path; shorter
/// numeric queries such as 6-digit pincodes stay on word FTS so pincode
/// searches keep working.
fn is_mobile_query(query: &str) -> bool {
    let digits = query.trim();
    (10..=12).contains(&digits.len()) && digits.bytes().all(|b| b.is_ascii_digit())
}

fn results_to_json(results: Vec<SearchResult>) -> Result<Vec<Value>> {
    results.into_iter()
        .map(|r| serde_json::to_value(r).map_err(|e| anyhow!("serialise result: {}", e)))
        .collect()
}

impl SearchEngine {
    /// Exact (mobile/identifier) and FTS5 trigram search across all shards.
    pub fn search(db: &DatabaseManager, query: &str, limit: usize) -> Result<String> {
        let query = query.trim();
        if query.is_empty() {
            return Err(anyhow!("Empty search query"));
        }
        let limit = limit.clamp(1, 200);
        let started = Instant::now();

        let mut results = if is_mobile_query(query) {
            db.search_by_mobile(query)?
        } else {
            db.fts5_search(query, limit)?
        };
        results.truncate(limit);
        let elapsed = started.elapsed().as_secs_f64() * 1000.0;

        Ok(json!({
            "query": query,
            "limit": limit,
            "total_shards": db.shard_count(),
            "shards_searched": db.shard_count(),
            "results": results_to_json(results)?,
            "response_time_ms": elapsed,
            "source": "sqlite_shards"
        })
        .to_string())
    }

    /// Batch exact lookup. Each status comes from a real query.
    pub fn batch_search(db: &DatabaseManager, numbers_json: &str) -> Result<String> {
        let numbers: Vec<String> = serde_json::from_str(numbers_json)
            .map_err(|e| anyhow!("Invalid numbers JSON: {}", e))?;
        let started = Instant::now();
        let mut results = Vec::with_capacity(numbers.len());

        for number in numbers {
            let found = db.search_by_mobile(&number)?;
            let first = found.first();
            results.push(json!({
                "number": number,
                "found": first.is_some(),
                "user_uid": first.map(|r| r.user_uid),
                "gid": first.map(|r| r.gid),
                "shard_no": first.map(|r| r.shard_no),
                "full_name": first.and_then(|r| r.full_name.clone()),
                "status": if first.is_some() { "Found" } else { "Not Found" }
            }));
        }

        Ok(json!({
            "total_numbers": results.len(),
            "results": results,
            "response_time_ms": started.elapsed().as_secs_f64() * 1000.0,
            "source": "sqlite_shards"
        })
        .to_string())
    }

    /// Reverse lookup by a real indexed field.
    pub fn reverse_search(db: &DatabaseManager, field: &str, value: &str) -> Result<String> {
        if value.trim().is_empty() {
            return Err(anyhow!("Empty reverse-search value"));
        }
        let started = Instant::now();
        let results = db.reverse_search(field, value)?;
        Ok(json!({
            "field": field,
            "value": value,
            "persons_found": results.len(),
            "results": results_to_json(results)?,
            "response_time_ms": started.elapsed().as_secs_f64() * 1000.0,
            "source": "sqlite_shards"
        })
        .to_string())
    }

    /// Typo-tolerant name matching using a real similarity score over real rows.
    pub fn fuzzy_match(db: &DatabaseManager, query: &str, threshold: f64) -> Result<String> {
        let query = query.trim();
        if query.is_empty() {
            return Err(anyhow!("Empty fuzzy query"));
        }
        let threshold = threshold.clamp(0.0, 1.0);
        let started = Instant::now();
        let candidates = db.fts5_search(query, 200)?;
        let needle = query.to_lowercase();

        let mut matches = Vec::new();
        for candidate in candidates {
            let name = candidate.full_name.clone().unwrap_or_default().to_lowercase();
            let score = strsim::jaro_winkler(&needle, &name);
            if score >= threshold {
                matches.push(json!({
                    "similarity": score,
                    "full_name": candidate.full_name,
                    "user_uid": candidate.user_uid,
                    "gid": candidate.gid,
                    "shard_no": candidate.shard_no,
                    "primary_mobile": candidate.primary_mobile
                }));
            }
        }
        matches.sort_by(|a, b| {
            b["similarity"].as_f64().unwrap_or(0.0)
                .partial_cmp(&a["similarity"].as_f64().unwrap_or(0.0))
                .unwrap_or(std::cmp::Ordering::Equal)
        });

        Ok(json!({
            "query": query,
            "threshold": threshold,
            "algorithm": "jaro-winkler",
            "matches": matches,
            "response_time_ms": started.elapsed().as_secs_f64() * 1000.0,
            "source": "sqlite_shards"
        })
        .to_string())
    }

    /// Cross-field search: every token is resolved against real records.
    pub fn cross_field_search(db: &DatabaseManager, tokens_json: &str) -> Result<String> {
        let tokens: Vec<String> = serde_json::from_str(tokens_json)
            .map_err(|e| anyhow!("Invalid tokens JSON: {}", e))?;
        let started = Instant::now();
        let mut matches = Vec::new();

        for token in tokens {
            let token = token.trim();
            if token.is_empty() {
                continue;
            }
            let mobile_query = is_mobile_query(token);
            let hits = if mobile_query {
                db.search_by_mobile(token)?
            } else {
                db.fts5_search(token, 50)?
            };
            matches.push(json!({
                "token": token,
                "field": if mobile_query { "mobile" } else { "text" },
                "count": hits.len(),
                "results": results_to_json(hits)?
            }));
        }

        Ok(json!({
            "matches": matches,
            "response_time_ms": started.elapsed().as_secs_f64() * 1000.0,
            "source": "sqlite_shards"
        })
        .to_string())
    }
}
