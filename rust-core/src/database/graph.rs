//! Relationship edges and record counts across base shards + delta overlay.

use anyhow::{anyhow, Result};
use rusqlite::{params, OptionalExtension};

use super::gid::{decode_gid, encode_gid};
use super::DatabaseManager;

impl DatabaseManager {
    /// Resolve either a global id or a legacy shard-local uid to
    /// `(shard_no, local_uid)`. Legacy ids are resolved once by scanning shards.
    pub(super) fn resolve_node(&self, node_id: i64) -> Result<Option<(u32, i64)>> {
        if let Some((shard_no, local_uid)) = decode_gid(node_id) {
            if let Some(row) = self.delta_fetch_gid(node_id)? {
                if row.is_deleted {
                    return Ok(None);
                }
                return Ok(Some((shard_no, local_uid)));
            }
            let exists = self.shard_index_of(shard_no).is_some();
            return Ok(if exists { Some((shard_no, local_uid)) } else { None });
        }
        for (index, entry) in self.shard_entries() {
            let gid = encode_gid(entry.shard_no, node_id);
            if let Some(row) = self.delta_fetch_gid(gid)? {
                if row.is_deleted {
                    continue;
                }
                return Ok(Some((entry.shard_no, node_id)));
            }
            let exists = self.with_shard(index, |conn| {
                let row: Option<()> = conn
                    .query_row(
                        "SELECT 1 FROM indian_user_master
                         WHERE user_uid = ?1 AND COALESCE(is_deleted, 0) = 0",
                        params![node_id],
                        |_| Ok(()),
                    )
                    .optional()?;
                Ok(row.is_some())
            })?;
            if exists {
                return Ok(Some((entry.shard_no, node_id)));
            }
        }
        Ok(None)
    }

    /// Direct neighbours of a real record, read from the relationship tables.
    /// Returns `(neighbour_gid, real_relation_type)`. Cross-shard references
    /// are encoded with their explicit target shard id (or the local shard
    /// when the legacy column is NULL). No synthetic nodes or edges.
    pub fn neighbors(&self, node_id: i64) -> Result<Vec<(i64, String)>> {
        let mut edges: Vec<(i64, String)> = Vec::new();
        let Some((home_shard, local_uid)) = self.resolve_node(node_id)? else {
            return Ok(edges);
        };

        for index in 0..self.shard_count() {
            let shard_no = self
                .shard_no(index)
                .ok_or_else(|| anyhow!("Shard index {} out of range", index))?;
            let shard_i64 = shard_no as i64;
            let home_i64 = home_shard as i64;

            let shard_edges: Vec<(i64, String)> = self.with_shard(index, |conn| {
                let mut out: Vec<(i64, String)> = Vec::new();
                {
                    // identity_links: canonical side (this row may live in any
                    // shard, so match the explicit or implicit shard id).
                    let mut stmt = conn.prepare(
                        "SELECT duplicate_uid, COALESCE(duplicate_shard_id, ?1), match_method
                         FROM identity_links
                         WHERE canonical_uid = ?2
                           AND COALESCE(canonical_shard_id, ?1) = ?3
                           AND status = 'confirmed'",
                    )?;
                    let rows = stmt.query_map(params![shard_i64, local_uid, home_i64], |r| {
                        let target_shard: i64 = r.get(1)?;
                        let method: Option<String> = r.get(2)?;
                        let target_uid: i64 = r.get(0)?;
                        Ok((
                            encode_gid(target_shard as u32, target_uid),
                            format!("identity:{}", method.unwrap_or_default()),
                        ))
                    })?;
                    for row in rows {
                        out.push(row?);
                    }
                }
                {
                    // identity_links: duplicate side.
                    let mut stmt = conn.prepare(
                        "SELECT canonical_uid, COALESCE(canonical_shard_id, ?1), match_method
                         FROM identity_links
                         WHERE duplicate_uid = ?2
                           AND COALESCE(duplicate_shard_id, ?1) = ?3
                           AND status = 'confirmed'",
                    )?;
                    let rows = stmt.query_map(params![shard_i64, local_uid, home_i64], |r| {
                        let target_shard: i64 = r.get(1)?;
                        let method: Option<String> = r.get(2)?;
                        let target_uid: i64 = r.get(0)?;
                        Ok((
                            encode_gid(target_shard as u32, target_uid),
                            format!("identity:{}", method.unwrap_or_default()),
                        ))
                    })?;
                    for row in rows {
                        out.push(row?);
                    }
                }
                if shard_no == home_shard {
                    // family_relationships: user_uid is local to this shard.
                    let mut stmt = conn.prepare(
                        "SELECT related_user_uid, COALESCE(related_shard_id, ?1), relation_code
                         FROM family_relationships
                         WHERE user_uid = ?2
                           AND related_user_uid IS NOT NULL
                           AND NOT EXISTS (
                               SELECT 1 FROM relation_validity rv
                               WHERE rv.relation_id = family_relationships.relation_id
                                 AND rv.status = 'ended'
                           )",
                    )?;
                    let rows = stmt.query_map(params![shard_i64, local_uid], |r| {
                        let target_shard: i64 = r.get(1)?;
                        let target_uid: i64 = r.get(0)?;
                        Ok((
                            encode_gid(target_shard as u32, target_uid),
                            format!("family:{}", r.get::<_, String>(2)?),
                        ))
                    })?;
                    for row in rows {
                        out.push(row?);
                    }
                }
                {
                    // family_relationships: inbound side. Target shard is the
                    // explicit related_shard_id, or this shard when NULL.
                    let mut stmt = conn.prepare(
                        "SELECT user_uid, relation_code FROM family_relationships
                         WHERE related_user_uid = ?1
                           AND COALESCE(related_shard_id, ?2) = ?3
                           AND NOT EXISTS (
                               SELECT 1 FROM relation_validity rv
                               WHERE rv.relation_id = family_relationships.relation_id
                                 AND rv.status = 'ended'
                           )",
                    )?;
                    let rows = stmt.query_map(params![local_uid, shard_i64, home_i64], |r| {
                        let source_uid: i64 = r.get(0)?;
                        Ok((
                            encode_gid(shard_no, source_uid),
                            format!("family:{}", r.get::<_, String>(1)?),
                        ))
                    })?;
                    for row in rows {
                        out.push(row?);
                    }
                }
                Ok(out)
            })?;
            edges.extend(shard_edges);
        }

        edges.sort();
        edges.dedup();
        Ok(edges)
    }

    /// Every real edge in the shards, for community detection. Endpoints are
    /// global ids encoded with the shard that owns each endpoint.
    pub fn all_edges(&self) -> Result<Vec<(i64, i64, String)>> {
        let mut edges: Vec<(i64, i64, String)> = Vec::new();
        for index in 0..self.shard_count() {
            let shard_no = self
                .shard_no(index)
                .ok_or_else(|| anyhow!("Shard index {} out of range", index))?;
            let shard_i64 = shard_no as i64;
            let shard_edges: Vec<(i64, i64, String)> = self.with_shard(index, |conn| {
                let mut out: Vec<(i64, i64, String)> = Vec::new();
                {
                    let mut stmt = conn.prepare(
                        "SELECT canonical_uid, COALESCE(canonical_shard_id, ?1),
                                duplicate_uid, COALESCE(duplicate_shard_id, ?1), match_method
                         FROM identity_links
                         WHERE status = 'confirmed'",
                    )?;
                    let rows = stmt.query_map(params![shard_i64], |r| {
                        let canonical_uid: i64 = r.get(0)?;
                        let canonical_shard: i64 = r.get(1)?;
                        let duplicate_uid: i64 = r.get(2)?;
                        let duplicate_shard: i64 = r.get(3)?;
                        let method: Option<String> = r.get(4)?;
                        Ok((
                            encode_gid(canonical_shard as u32, canonical_uid),
                            encode_gid(duplicate_shard as u32, duplicate_uid),
                            format!("identity:{}", method.unwrap_or_default()),
                        ))
                    })?;
                    for row in rows {
                        out.push(row?);
                    }
                }
                {
                    let mut stmt = conn.prepare(
                        "SELECT user_uid, related_user_uid, COALESCE(related_shard_id, ?1), relation_code
                         FROM family_relationships
                         WHERE related_user_uid IS NOT NULL
                           AND NOT EXISTS (
                               SELECT 1 FROM relation_validity rv
                               WHERE rv.relation_id = family_relationships.relation_id
                                 AND rv.status = 'ended'
                           )",
                    )?;
                    let rows = stmt.query_map(params![shard_i64], |r| {
                        let source_uid: i64 = r.get(0)?;
                        let target_uid: i64 = r.get(1)?;
                        let target_shard: i64 = r.get(2)?;
                        Ok((
                            encode_gid(shard_no, source_uid),
                            encode_gid(target_shard as u32, target_uid),
                            format!("family:{}", r.get::<_, String>(3)?),
                        ))
                    })?;
                    for row in rows {
                        out.push(row?);
                    }
                }
                Ok(out)
            })?;
            edges.extend(shard_edges);
        }
        edges.sort();
        edges.dedup();
        Ok(edges)
    }

    /// Get record count across all shards, adjusted for overlay tombstones,
    /// replacements and new records.
    pub fn total_records(&self) -> Result<u64> {
        let mut total: i64 = 0;
        for index in 0..self.shard_count() {
            let count: i64 = self.with_shard(index, |conn| {
                let count: i64 = conn.query_row(
                    "SELECT COUNT(*) FROM indian_user_master WHERE COALESCE(is_deleted, 0) = 0",
                    [],
                    |row| row.get(0),
                )?;
                Ok(count)
            })?;
            total += count;
        }
        if let Some(delta) = self.delta.as_ref() {
            let conn = delta
                .lock()
                .map_err(|e| anyhow!("Delta lock poisoned: {}", e))?;
            let deleted_base: i64 = conn.query_row(
                "SELECT COUNT(*) FROM delta_records WHERE had_base = 1 AND is_deleted = 1",
                [],
                |row| row.get(0),
            )?;
            let added: i64 = conn.query_row(
                "SELECT COUNT(*) FROM delta_records WHERE had_base = 0 AND is_deleted = 0",
                [],
                |row| row.get(0),
            )?;
            total = total - deleted_base + added;
        }
        Ok(total.max(0) as u64)
    }
}
