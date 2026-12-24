//! Tokenising, FTS query construction and vocabulary-based fuzzy expansion.

use anyhow::Result;
use rusqlite::{params, Connection, OptionalExtension};
use std::collections::HashSet;

use super::gid::decode_gid;

const MAX_QUERY_TOKENS: usize = 8;
const MAX_FUZZY_VARIANTS: usize = 4;
const FUZZY_MIN_SCORE: f64 = 0.80;
const VOCAB_CANDIDATE_LIMIT: i64 = 300;

/// Split a user query into lowercase alphanumeric tokens.
pub(super) fn search_tokens(query: &str) -> Vec<String> {
    let mut tokens: Vec<String> = Vec::new();
    for part in query.split(|c: char| !c.is_alphanumeric()) {
        let token = part.to_lowercase();
        if token.is_empty() || token.chars().count() > 64 {
            continue;
        }
        if !tokens.contains(&token) {
            tokens.push(token);
        }
        if tokens.len() >= MAX_QUERY_TOKENS {
            break;
        }
    }
    tokens
}

fn quoted_prefix(token: &str) -> String {
    format!("\"{}\"*", token.replace('"', "\"\""))
}

fn quoted_phrase(token: &str) -> String {
    format!("\"{}\"", token.replace('"', "\"\""))
}

/// Prefix-match query requiring every query token, e.g. `"asha"* AND "rani"*`.
pub(super) fn prefix_fts_query(tokens: &[String]) -> Option<String> {
    if tokens.is_empty() {
        return None;
    }
    let parts: Vec<String> = tokens.iter().map(|token| quoted_prefix(token)).collect();
    Some(parts.join(" AND "))
}

pub(super) fn vocab_ready_on_conn(conn: &Connection) -> Result<bool> {
    let state: Option<String> = conn
        .query_row(
            "SELECT value FROM index_meta WHERE key = 'vocab_state'",
            [],
            |row| row.get(0),
        )
        .optional()?;
    Ok(state.as_deref() == Some("ready"))
}

/// Run one derived-index FTS query and keep only hits belonging to ready
/// shards, de-duplicated by gid.
pub(super) fn run_index_fts(
    conn: &Connection,
    fts_query: &str,
    fetch_limit: i64,
    ready_set: &HashSet<u32>,
    hits: &mut Vec<(i64, f64)>,
    seen: &mut HashSet<i64>,
) -> Result<()> {
    if ready_set.is_empty() {
        return Ok(());
    }
    let mut stmt = conn.prepare(
        "SELECT rowid, bm25(record_fts) FROM record_fts
         WHERE record_fts MATCH ?1
         ORDER BY bm25(record_fts)
         LIMIT ?2",
    )?;
    let rows = stmt.query_map(params![fts_query, fetch_limit], |row| {
        Ok((row.get::<_, i64>(0)?, row.get::<_, f64>(1)?))
    })?;
    for row in rows {
        let (gid, score) = row?;
        let Some((shard_no, _)) = decode_gid(gid) else {
            continue;
        };
        if !ready_set.contains(&shard_no) {
            continue;
        }
        if seen.insert(gid) {
            hits.push((gid, score));
        }
    }
    Ok(())
}

fn trigram_match_query(token: &str) -> Option<String> {
    let chars: Vec<char> = token.chars().collect();
    if chars.len() < 3 {
        return None;
    }
    let mut grams: Vec<String> = Vec::new();
    for window in chars.windows(3) {
        let gram: String = window.iter().copied().collect();
        let quoted = quoted_phrase(&gram);
        if !grams.contains(&quoted) {
            grams.push(quoted);
        }
        if grams.len() >= 12 {
            break;
        }
    }
    if grams.is_empty() {
        None
    } else {
        Some(grams.join(" OR "))
    }
}

/// Vocabulary terms with a similar spelling to `token`, ranked by real
/// Jaro-Winkler similarity over the persisted trigram vocabulary index.
fn fuzzy_vocab_candidates(conn: &Connection, token: &str) -> Result<Vec<String>> {
    let Some(match_query) = trigram_match_query(token) else {
        return Ok(Vec::new());
    };
    let mut stmt = conn.prepare(
        "SELECT v.term
         FROM vocab_fts
         JOIN vocab v ON v.rowid = vocab_fts.rowid
         WHERE vocab_fts MATCH ?1
         LIMIT ?2",
    )?;
    let rows = stmt.query_map(params![match_query, VOCAB_CANDIDATE_LIMIT], |row| {
        row.get::<_, String>(0)
    })?;
    let mut scored: Vec<(f64, String)> = Vec::new();
    for row in rows {
        let term = row?;
        if term == token {
            continue;
        }
        let score = strsim::jaro_winkler(token, &term);
        if score >= FUZZY_MIN_SCORE {
            scored.push((score, term));
        }
    }
    scored.sort_by(|a, b| {
        b.0.partial_cmp(&a.0)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then_with(|| a.1.cmp(&b.1))
    });
    let mut out: Vec<String> = Vec::new();
    for (_, term) in scored {
        if !out.contains(&term) {
            out.push(term);
        }
        if out.len() >= MAX_FUZZY_VARIANTS {
            break;
        }
    }
    Ok(out)
}

/// Build a typo-tolerant prefix query using vocabulary neighbours. Returns
/// `None` when no token has a fuzzy variant worth searching.
pub(super) fn build_fuzzy_fts_query(
    conn: &Connection,
    tokens: &[String],
) -> Result<Option<String>> {
    let mut groups: Vec<String> = Vec::new();
    let mut expanded = false;
    for token in tokens {
        let mut variants: Vec<String> = vec![token.clone()];
        if token.chars().count() >= 3 {
            for candidate in fuzzy_vocab_candidates(conn, token)? {
                if !variants.contains(&candidate) {
                    variants.push(candidate);
                }
                if variants.len() > MAX_FUZZY_VARIANTS {
                    break;
                }
            }
        }
        if variants.len() > 1 {
            expanded = true;
            let options: Vec<String> = variants
                .iter()
                .map(|variant| quoted_prefix(variant))
                .collect();
            groups.push(format!("({})", options.join(" OR ")));
        } else {
            groups.push(quoted_prefix(token));
        }
    }
    if !expanded {
        return Ok(None);
    }
    Ok(Some(groups.join(" AND ")))
}
