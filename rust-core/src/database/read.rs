//! Record loading with delta-overlay precedence over read-only base shards.

use anyhow::{anyhow, Result};
use rusqlite::params;
use serde_json::json;

use super::delta::delta_record_json;
use super::gid::{decode_gid, encode_gid};
use super::DatabaseManager;

impl DatabaseManager {
    /// Get full record by shard-local user_uid or global id. The delta
    /// overlay is checked first: tombstones return `None`, edited/new records
    /// return the overlay version. Legacy local ids keep the old scan order
    /// (callers that have a gid should use it to avoid ambiguity).
    pub fn get_record(&self, user_uid: i64) -> Result<Option<serde_json::Value>> {
        if let Some((shard_no, local_uid)) = decode_gid(user_uid) {
            if let Some(row) = self.delta_fetch_gid(user_uid)? {
                return Ok(if row.is_deleted {
                    None
                } else {
                    Some(delta_record_json(&row))
                });
            }
            if let Some(index) = self.shard_index_of(shard_no) {
                return self.load_record(index, local_uid);
            }
            return Ok(None);
        }

        for (index, entry) in self.shard_entries() {
            let gid = encode_gid(entry.shard_no, user_uid);
            if let Some(row) = self.delta_fetch_gid(gid)? {
                if row.is_deleted {
                    continue;
                }
                return Ok(Some(delta_record_json(&row)));
            }
            if let Some(record) = self.load_record(index, user_uid)? {
                return Ok(Some(record));
            }
        }
        Ok(None)
    }

    /// Fetch a record using its collision-free global id.
    pub fn get_record_by_gid(&self, gid: i64) -> Result<Option<serde_json::Value>> {
        let (shard_no, user_uid) =
            decode_gid(gid).ok_or_else(|| anyhow!("Invalid global record id {}", gid))?;
        if let Some(row) = self.delta_fetch_gid(gid)? {
            return Ok(if row.is_deleted {
                None
            } else {
                Some(delta_record_json(&row))
            });
        }
        let index = self
            .shard_index_of(shard_no)
            .ok_or_else(|| anyhow!("Shard {} not found for gid {}", shard_no, gid))?;
        self.load_record(index, user_uid)
    }

    /// Map any legacy local uid or gid to the canonical global id that
    /// [`get_record`] resolves to (used to normalise graph entry points).
    pub fn canonical_gid(&self, node_id: i64) -> Result<Option<i64>> {
        match self.get_record(node_id)? {
            Some(record) => Ok(record
                .get("gid")
                .and_then(|value| value.as_i64())
                .or(Some(node_id))),
            None => Ok(None),
        }
    }

    pub(super) fn load_record(
        &self,
        index: usize,
        user_uid: i64,
    ) -> Result<Option<serde_json::Value>> {
        let shard_no = self
            .shard_no(index)
            .ok_or_else(|| anyhow!("Shard index {} out of range", index))?;
        let gid = encode_gid(shard_no, user_uid);
        let found: Option<(serde_json::Value, Option<Vec<u8>>)> = self.with_shard(index, |conn| {
            let mut stmt = conn.prepare(
                "SELECT full_name, father_name, mother_name, spouse_name, dob, gender, blood_group,
                        marital_status, primary_mobile, alt_mobile, whatsapp_number, truecaller_name,
                        telecom_operator, telecom_circle, primary_email, alt_email,
                        house_building, street_locality, landmark, village_city, tehsil_block,
                        district, state, pincode, latitude, longitude,
                        aadhaar_id, pan_number, voter_epic_no, driving_license_no, passport_no,
                        ration_card_no, uan_epfo_no, abha_health_id,
                        instagram_id, facebook_url, twitter_x_handle, linkedin_url,
                        telegram_username, telegram_user_id, device_model, device_os,
                        last_known_ip, upi_handles, bank_name, ifsc_code, gstin_number,
                        income_bracket, qualification, occupation_role, company_organization,
                        vehicle_rc_numbers, electricity_consumer_no, lpg_consumer_id,
                        data_sources, shard_id, record_version, updated_at, zstd_payload
                 FROM indian_user_master
                 WHERE user_uid = ?1
                   AND COALESCE(is_deleted, 0) = 0",
            )?;

            let row = stmt.query_row(params![user_uid], |row| {
                let mut record = serde_json::Map::new();

                record.insert("user_uid".to_string(), json!(user_uid));
                record.insert("gid".to_string(), json!(gid));
                record.insert("shard_no".to_string(), json!(shard_no));
                record.insert("full_name".to_string(), json!(row.get::<_, Option<String>>(0)?));
                record.insert("father_name".to_string(), json!(row.get::<_, Option<String>>(1)?));
                record.insert("mother_name".to_string(), json!(row.get::<_, Option<String>>(2)?));
                record.insert("spouse_name".to_string(), json!(row.get::<_, Option<String>>(3)?));
                record.insert("dob".to_string(), json!(row.get::<_, Option<String>>(4)?));
                record.insert("gender".to_string(), json!(row.get::<_, Option<String>>(5)?));
                record.insert("blood_group".to_string(), json!(row.get::<_, Option<String>>(6)?));
                record.insert("marital_status".to_string(), json!(row.get::<_, Option<String>>(7)?));
                record.insert("primary_mobile".to_string(), json!(row.get::<_, Option<String>>(8)?));
                record.insert("alt_mobile".to_string(), json!(row.get::<_, Option<String>>(9)?));
                record.insert("whatsapp_number".to_string(), json!(row.get::<_, Option<String>>(10)?));
                record.insert("truecaller_name".to_string(), json!(row.get::<_, Option<String>>(11)?));
                record.insert("telecom_operator".to_string(), json!(row.get::<_, Option<String>>(12)?));
                record.insert("telecom_circle".to_string(), json!(row.get::<_, Option<String>>(13)?));
                record.insert("primary_email".to_string(), json!(row.get::<_, Option<String>>(14)?));
                record.insert("alt_email".to_string(), json!(row.get::<_, Option<String>>(15)?));
                record.insert("house_building".to_string(), json!(row.get::<_, Option<String>>(16)?));
                record.insert("street_locality".to_string(), json!(row.get::<_, Option<String>>(17)?));
                record.insert("landmark".to_string(), json!(row.get::<_, Option<String>>(18)?));
                record.insert("village_city".to_string(), json!(row.get::<_, Option<String>>(19)?));
                record.insert("tehsil_block".to_string(), json!(row.get::<_, Option<String>>(20)?));
                record.insert("district".to_string(), json!(row.get::<_, Option<String>>(21)?));
                record.insert("state".to_string(), json!(row.get::<_, Option<String>>(22)?));
                record.insert("pincode".to_string(), json!(row.get::<_, Option<String>>(23)?));
                record.insert("latitude".to_string(), json!(row.get::<_, Option<f64>>(24)?));
                record.insert("longitude".to_string(), json!(row.get::<_, Option<f64>>(25)?));
                record.insert("aadhaar_id".to_string(), json!(row.get::<_, Option<String>>(26)?));
                record.insert("pan_number".to_string(), json!(row.get::<_, Option<String>>(27)?));
                record.insert("voter_epic_no".to_string(), json!(row.get::<_, Option<String>>(28)?));
                record.insert("driving_license_no".to_string(), json!(row.get::<_, Option<String>>(29)?));
                record.insert("passport_no".to_string(), json!(row.get::<_, Option<String>>(30)?));
                record.insert("ration_card_no".to_string(), json!(row.get::<_, Option<String>>(31)?));
                record.insert("uan_epfo_no".to_string(), json!(row.get::<_, Option<String>>(32)?));
                record.insert("abha_health_id".to_string(), json!(row.get::<_, Option<String>>(33)?));
                record.insert("instagram_id".to_string(), json!(row.get::<_, Option<String>>(34)?));
                record.insert("facebook_url".to_string(), json!(row.get::<_, Option<String>>(35)?));
                record.insert("twitter_x_handle".to_string(), json!(row.get::<_, Option<String>>(36)?));
                record.insert("linkedin_url".to_string(), json!(row.get::<_, Option<String>>(37)?));
                record.insert("telegram_username".to_string(), json!(row.get::<_, Option<String>>(38)?));
                record.insert("telegram_user_id".to_string(), json!(row.get::<_, Option<String>>(39)?));
                record.insert("device_model".to_string(), json!(row.get::<_, Option<String>>(40)?));
                record.insert("device_os".to_string(), json!(row.get::<_, Option<String>>(41)?));
                record.insert("last_known_ip".to_string(), json!(row.get::<_, Option<String>>(42)?));
                record.insert("upi_handles".to_string(), json!(row.get::<_, Option<String>>(43)?));
                record.insert("bank_name".to_string(), json!(row.get::<_, Option<String>>(44)?));
                record.insert("ifsc_code".to_string(), json!(row.get::<_, Option<String>>(45)?));
                record.insert("gstin_number".to_string(), json!(row.get::<_, Option<String>>(46)?));
                record.insert("income_bracket".to_string(), json!(row.get::<_, Option<String>>(47)?));
                record.insert("qualification".to_string(), json!(row.get::<_, Option<String>>(48)?));
                record.insert("occupation_role".to_string(), json!(row.get::<_, Option<String>>(49)?));
                record.insert("company_organization".to_string(), json!(row.get::<_, Option<String>>(50)?));
                record.insert("vehicle_rc_numbers".to_string(), json!(row.get::<_, Option<String>>(51)?));
                record.insert("electricity_consumer_no".to_string(), json!(row.get::<_, Option<String>>(52)?));
                record.insert("lpg_consumer_id".to_string(), json!(row.get::<_, Option<String>>(53)?));
                record.insert("data_sources".to_string(), json!(row.get::<_, Option<String>>(54)?));
                record.insert("shard_id".to_string(), json!(row.get::<_, Option<i64>>(55)?));
                record.insert("record_version".to_string(), json!(row.get::<_, Option<i64>>(56)?));
                record.insert("updated_at".to_string(), json!(row.get::<_, Option<String>>(57)?));

                let zstd_payload: Option<Vec<u8>> = row.get(58)?;
                Ok((serde_json::Value::Object(record), zstd_payload))
            });

            match row {
                Ok(found) => Ok(Some(found)),
                Err(rusqlite::Error::QueryReturnedNoRows) => Ok(None),
                Err(e) => Err(anyhow!(e)),
            }
        })?;

        let Some((mut record, zstd_payload)) = found else {
            return Ok(None);
        };

        if let Some(compressed) = zstd_payload {
            let decompressed = self.zstd.decompress(&compressed)?;
            let payload: serde_json::Value = serde_json::from_slice(&decompressed)?;
            let (Some(obj), Some(record_obj)) = (payload.as_object(), record.as_object_mut()) else {
                return Ok(Some(record));
            };
            // Fixed columns are the authoritative source of truth. Never let a
            // decompressed payload overwrite a real fixed-column value; it may
            // only fill columns that are NULL (e.g. extra fields on save).
            for (k, v) in obj {
                let is_missing = match record_obj.get(k) {
                    None => true,
                    Some(existing) => existing.is_null(),
                };
                if is_missing {
                    record_obj.insert(k.clone(), v.clone());
                }
            }
        }

        Ok(Some(record))
    }
}
