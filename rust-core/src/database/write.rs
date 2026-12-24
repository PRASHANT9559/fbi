//! Record writes: merge into the delta overlay (base shards stay untouched).

use anyhow::{anyhow, Result};
use rusqlite::{params, OptionalExtension};
use serde_json::{json, Map, Value};

use super::delta::delta_record_json;
use super::gid::{decode_gid, encode_gid};
use super::DatabaseManager;

fn scalar_text(value: &Value) -> Option<String> {
    match value {
        Value::String(text) => {
            let trimmed = text.trim();
            if trimmed.is_empty() {
                None
            } else {
                Some(trimmed.to_string())
            }
        }
        Value::Number(number) => Some(number.to_string()),
        Value::Bool(flag) => Some(flag.to_string()),
        _ => None,
    }
}

fn normalize_gender(text: &str) -> String {
    match text.trim().to_uppercase().as_str() {
        "M" | "MALE" => "M".to_string(),
        "F" | "FEMALE" => "F".to_string(),
        "O" | "OTHER" => "O".to_string(),
        "U" | "UNKNOWN" => "U".to_string(),
        _ => text.trim().to_string(),
    }
}

/// Merge supplied fields into a canonical record map. Engine-managed metadata
/// is never overwritten from user input; an empty string/null clears a field.
pub(super) fn apply_record_fields(
    canonical: &mut Map<String, Value>,
    updates: &Map<String, Value>,
) {
    for (key, value) in updates {
        if matches!(
            key.as_str(),
            "user_uid"
                | "gid"
                | "shard_no"
                | "shard_id"
                | "record_version"
                | "is_deleted"
                | "deleted_at"
                | "updated_at"
                | "zstd_payload"
        ) {
            continue;
        }
        if value.is_null() {
            canonical.remove(key);
            continue;
        }
        if key == "gender" {
            if let Some(text) = scalar_text(value) {
                canonical.insert(key.clone(), json!(normalize_gender(&text)));
                continue;
            }
        }
        match value {
            Value::String(text) => {
                let trimmed = text.trim();
                if trimmed.is_empty() {
                    canonical.remove(key);
                } else {
                    canonical.insert(key.clone(), json!(trimmed));
                }
            }
            _ => {
                canonical.insert(key.clone(), value.clone());
            }
        }
    }
}

pub(super) fn blank_record_map() -> Map<String, Value> {
    Map::new()
}

impl DatabaseManager {
    /// Insert or update a record in the durable delta overlay.
    ///
    /// Base shards stay read-only. Updates accept either a gid or a legacy
    /// shard-local uid; the effective record (delta overlay over base) is
    /// loaded, the supplied fields are merged without wiping untouched fields,
    /// and the full canonical JSON is stored as an overlay row with exact keys
    /// refreshed. New records get collision-free local ids allocated above the
    /// highest shard's `MAX(user_uid)` under the delta shard id. The return
    /// value is always the global id.
    pub fn save_record(&self, user_uid: Option<i64>, record: &serde_json::Value) -> Result<i64> {
        let empty_obj = serde_json::Map::new();
        let obj = record.as_object().unwrap_or(&empty_obj);
        let now = self.delta_now()?;

        if let Some(uid) = user_uid {
            let (gid, shard_no, local_uid, had_base, existing) =
                self.resolve_existing_for_write(uid)?;
            let mut canonical = existing.as_object().cloned().unwrap_or_default();
            canonical.remove("gid");
            canonical.remove("shard_no");
            let prior_version = canonical
                .get("record_version")
                .and_then(|value| value.as_i64())
                .unwrap_or(1);
            apply_record_fields(&mut canonical, obj);
            canonical.insert("user_uid".to_string(), json!(local_uid));
            canonical.insert("record_version".to_string(), json!(prior_version + 1));
            canonical.insert("updated_at".to_string(), json!(now));
            let origin = if had_base { "edit" } else { "new" };
            self.upsert_delta_record(
                gid, shard_no, local_uid, &canonical, false, origin, had_base, &now,
            )?;
            Ok(gid)
        } else {
            // New records are assigned to the highest-numbered shard's global
            // id space without writing that base shard. The per-shard counter
            // starts above MAX(user_uid) so new gids can never collide with a
            // later import into the same shard.
            let (shard_index, shard_entry) = self
                .shard_entries()
                .into_iter()
                .last()
                .ok_or_else(|| anyhow!("No shards available"))?;
            let shard_no = shard_entry.shard_no;
            let max_local: i64 = self.with_shard(shard_index, |conn| {
                let max: Option<i64> = conn.query_row(
                    "SELECT MAX(user_uid) FROM indian_user_master",
                    [],
                    |row| row.get(0),
                )?;
                Ok(max.unwrap_or(0))
            })?;

            let delta = self
                .delta
                .as_ref()
                .ok_or_else(|| anyhow!("Delta overlay database is unavailable"))?;
            let local_uid = {
                let mut conn = delta
                    .lock()
                    .map_err(|e| anyhow!("Delta lock poisoned: {}", e))?;
                let tx = conn.transaction()?;
                let meta_key = format!("next_uid_{}", shard_no);
                let stored_next: Option<String> = tx
                    .query_row(
                        "SELECT value FROM delta_meta WHERE key = ?1",
                        params![meta_key.as_str()],
                        |row| row.get(0),
                    )
                    .optional()?;
                let next_uid = stored_next
                    .and_then(|value| value.parse::<i64>().ok())
                    .filter(|value| *value > max_local)
                    .unwrap_or_else(|| max_local.saturating_add(1))
                    .max(1);
                tx.execute(
                    "INSERT OR REPLACE INTO delta_meta(key, value) VALUES (?1, ?2)",
                    params![meta_key.as_str(), (next_uid + 1).to_string()],
                )?;
                tx.commit()?;
                next_uid
            };
            let gid = encode_gid(shard_no, local_uid);
            let mut canonical = blank_record_map();
            apply_record_fields(&mut canonical, obj);
            canonical.insert("user_uid".to_string(), json!(local_uid));
            canonical.insert("record_version".to_string(), json!(1));
            canonical.insert("updated_at".to_string(), json!(now));
            self.upsert_delta_record(
                gid, shard_no, local_uid, &canonical, false, "new", false, &now,
            )?;
            Ok(gid)
        }
    }

    /// Soft-delete a record by writing a durable tombstone into the delta
    /// overlay. The base shard is untouched; searches, reads and counts hide
    /// the record. Returns the tombstoned global id.
    pub fn delete_record(&self, user_uid: i64) -> Result<i64> {
        let (gid, shard_no, local_uid, had_base, existing) =
            self.resolve_existing_for_write(user_uid)?;
        let now = self.delta_now()?;
        let version = existing
            .get("record_version")
            .and_then(|value| value.as_i64())
            .unwrap_or(1)
            + 1;
        let mut tombstone = serde_json::Map::new();
        tombstone.insert("user_uid".to_string(), json!(local_uid));
        tombstone.insert("record_version".to_string(), json!(version));
        tombstone.insert("updated_at".to_string(), json!(now));
        self.upsert_delta_record(
            gid, shard_no, local_uid, &tombstone, true, "delete", had_base, &now,
        )?;
        Ok(gid)
    }

    /// Resolve an update/delete target to its effective record. Gids address
    /// exactly one shard slot; legacy local ids follow the scan order used by
    /// [`Self::get_record`], with delta overrides and tombstones applied.
    fn resolve_existing_for_write(
        &self,
        uid: i64,
    ) -> Result<(i64, u32, i64, bool, serde_json::Value)> {
        if let Some((shard_no, local_uid)) = decode_gid(uid) {
            let index = self
                .shard_index_of(shard_no)
                .ok_or_else(|| anyhow!("Shard {} not found for gid {}", shard_no, uid))?;
            if let Some(row) = self.delta_fetch_gid(uid)? {
                if row.is_deleted {
                    return Err(anyhow!("No record found for user_uid {}", uid));
                }
                return Ok((
                    uid,
                    shard_no,
                    local_uid,
                    row.had_base,
                    delta_record_json(&row),
                ));
            }
            match self.load_record(index, local_uid)? {
                Some(record) => Ok((uid, shard_no, local_uid, true, record)),
                None => Err(anyhow!("No record found for user_uid {}", uid)),
            }
        } else {
            for (index, entry) in self.shard_entries() {
                let gid = encode_gid(entry.shard_no, uid);
                if let Some(row) = self.delta_fetch_gid(gid)? {
                    if row.is_deleted {
                        continue;
                    }
                    return Ok((
                        gid,
                        entry.shard_no,
                        uid,
                        row.had_base,
                        delta_record_json(&row),
                    ));
                }
                if let Some(record) = self.load_record(index, uid)? {
                    return Ok((gid, entry.shard_no, uid, true, record));
                }
            }
            Err(anyhow!("No record found for user_uid {}", uid))
        }
    }
}
