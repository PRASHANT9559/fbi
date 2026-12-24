//! Column projection for derived-index construction.

use anyhow::Result;
use rusqlite::{params, Connection};

const INDEX_ROW_SQL: &str = "
SELECT user_uid, COALESCE(is_deleted, 0),
       TRIM(
         COALESCE(full_name, '') || ' ' ||
         COALESCE(father_name, '') || ' ' ||
         COALESCE(mother_name, '') || ' ' ||
         COALESCE(spouse_name, '') || ' ' ||
         COALESCE(primary_mobile, '') || ' ' ||
         COALESCE(alt_mobile, '') || ' ' ||
         COALESCE(whatsapp_number, '') || ' ' ||
         COALESCE(truecaller_name, '') || ' ' ||
         COALESCE(primary_email, '') || ' ' ||
         COALESCE(alt_email, '') || ' ' ||
         COALESCE(street_locality, '') || ' ' ||
         COALESCE(village_city, '') || ' ' ||
         COALESCE(district, '') || ' ' ||
         COALESCE(state, '') || ' ' ||
         COALESCE(pincode, '') || ' ' ||
         COALESCE(pan_number, '') || ' ' ||
         COALESCE(aadhaar_id, '') || ' ' ||
         COALESCE(passport_no, '') || ' ' ||
         COALESCE(ration_card_no, '') || ' ' ||
         COALESCE(uan_epfo_no, '') || ' ' ||
         COALESCE(abha_health_id, '') || ' ' ||
         COALESCE(instagram_id, '') || ' ' ||
         COALESCE(facebook_url, '') || ' ' ||
         COALESCE(twitter_x_handle, '') || ' ' ||
         COALESCE(linkedin_url, '') || ' ' ||
         COALESCE(telegram_username, '') || ' ' ||
         COALESCE(voter_epic_no, '') || ' ' ||
         COALESCE(driving_license_no, '') || ' ' ||
         COALESCE(vehicle_rc_numbers, '') || ' ' ||
         COALESCE(upi_handles, '') || ' ' ||
         COALESCE(bank_name, '') || ' ' ||
         COALESCE(ifsc_code, '') || ' ' ||
         COALESCE(gstin_number, '') || ' ' ||
         COALESCE(company_organization, '') || ' ' ||
         COALESCE(device_model, '') || ' ' ||
         COALESCE(last_known_ip, '')
       ),
       primary_mobile, alt_mobile, whatsapp_number, primary_email, alt_email,
       pincode, pan_number, aadhaar_id, voter_epic_no, driving_license_no,
       passport_no, ration_card_no, uan_epfo_no, abha_health_id, gstin_number,
       ifsc_code, vehicle_rc_numbers, full_name, village_city, state, district
FROM indian_user_master
WHERE user_uid > ?1
ORDER BY user_uid
LIMIT ?2";

pub(super) struct IndexRow {
    pub(super) local_uid: i64,
    pub(super) is_deleted: bool,
    pub(super) search_text: String,
    pub(super) primary_mobile: Option<String>,
    pub(super) alt_mobile: Option<String>,
    pub(super) whatsapp_number: Option<String>,
    pub(super) primary_email: Option<String>,
    pub(super) alt_email: Option<String>,
    pub(super) pincode: Option<String>,
    pub(super) pan_number: Option<String>,
    pub(super) aadhaar_id: Option<String>,
    pub(super) voter_epic_no: Option<String>,
    pub(super) driving_license_no: Option<String>,
    pub(super) passport_no: Option<String>,
    pub(super) ration_card_no: Option<String>,
    pub(super) uan_epfo_no: Option<String>,
    pub(super) abha_health_id: Option<String>,
    pub(super) gstin_number: Option<String>,
    pub(super) ifsc_code: Option<String>,
    pub(super) vehicle_rc_numbers: Option<String>,
    pub(super) full_name: Option<String>,
    pub(super) village_city: Option<String>,
    pub(super) state: Option<String>,
    pub(super) district: Option<String>,
}

impl IndexRow {
    pub(super) fn field(&self, column: &str) -> Option<&str> {
        let value = match column {
            "primary_mobile" => &self.primary_mobile,
            "alt_mobile" => &self.alt_mobile,
            "whatsapp_number" => &self.whatsapp_number,
            "primary_email" => &self.primary_email,
            "alt_email" => &self.alt_email,
            "pincode" => &self.pincode,
            "pan_number" => &self.pan_number,
            "aadhaar_id" => &self.aadhaar_id,
            "voter_epic_no" => &self.voter_epic_no,
            "driving_license_no" => &self.driving_license_no,
            "passport_no" => &self.passport_no,
            "ration_card_no" => &self.ration_card_no,
            "uan_epfo_no" => &self.uan_epfo_no,
            "abha_health_id" => &self.abha_health_id,
            "gstin_number" => &self.gstin_number,
            "ifsc_code" => &self.ifsc_code,
            "vehicle_rc_numbers" => &self.vehicle_rc_numbers,
            "full_name" => &self.full_name,
            "village_city" => &self.village_city,
            "state" => &self.state,
            "district" => &self.district,
            _ => return None,
        };
        value.as_deref()
    }
}

pub(super) fn fetch_index_rows(
    conn: &Connection,
    after_uid: i64,
    limit: i64,
) -> Result<Vec<IndexRow>> {
    let mut stmt = conn.prepare(INDEX_ROW_SQL)?;
    let rows = stmt.query_map(params![after_uid, limit], |row| {
        Ok(IndexRow {
            local_uid: row.get(0)?,
            is_deleted: row.get::<_, i64>(1)? != 0,
            search_text: row.get(2)?,
            primary_mobile: row.get(3)?,
            alt_mobile: row.get(4)?,
            whatsapp_number: row.get(5)?,
            primary_email: row.get(6)?,
            alt_email: row.get(7)?,
            pincode: row.get(8)?,
            pan_number: row.get(9)?,
            aadhaar_id: row.get(10)?,
            voter_epic_no: row.get(11)?,
            driving_license_no: row.get(12)?,
            passport_no: row.get(13)?,
            ration_card_no: row.get(14)?,
            uan_epfo_no: row.get(15)?,
            abha_health_id: row.get(16)?,
            gstin_number: row.get(17)?,
            ifsc_code: row.get(18)?,
            vehicle_rc_numbers: row.get(19)?,
            full_name: row.get(20)?,
            village_city: row.get(21)?,
            state: row.get(22)?,
            district: row.get(23)?,
        })
    })?;
    let mut out = Vec::new();
    for row in rows {
        out.push(row?);
    }
    Ok(out)
}
