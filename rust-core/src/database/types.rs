//! Public payload and search-result types.

use serde::{Deserialize, Serialize};

/// Flexible payload — stores variable fields as JSON
#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct FlexiblePayload {
    pub mother_name: Option<String>,
    pub spouse_name: Option<String>,
    pub dob: Option<String>,
    pub gender: Option<String>,
    pub blood_group: Option<String>,
    pub marital_status: Option<String>,
    pub whatsapp_number: Option<String>,
    pub truecaller_name: Option<String>,
    pub alt_email: Option<String>,
    pub house_building: Option<String>,
    pub street_locality: Option<String>,
    pub landmark: Option<String>,
    pub tehsil_block: Option<String>,
    pub district: Option<String>,
    pub latitude: Option<f64>,
    pub longitude: Option<f64>,
    pub aadhaar_id: Option<String>,
    pub voter_epic_no: Option<String>,
    pub driving_license_no: Option<String>,
    pub passport_no: Option<String>,
    pub ration_card_no: Option<String>,
    pub uan_epfo_no: Option<String>,
    pub abha_health_id: Option<String>,
    pub facebook_url: Option<String>,
    pub twitter_x_handle: Option<String>,
    pub linkedin_url: Option<String>,
    pub telegram_username: Option<String>,
    pub telegram_user_id: Option<String>,
    pub device_model: Option<String>,
    pub device_os: Option<String>,
    pub last_known_ip: Option<String>,
    pub bank_name: Option<String>,
    pub ifsc_code: Option<String>,
    pub gstin_number: Option<String>,
    pub income_bracket: Option<String>,
    pub qualification: Option<String>,
    pub occupation_role: Option<String>,
    pub company_organization: Option<String>,
    pub vehicle_rc_numbers: Option<String>,
    pub electricity_consumer_no: Option<String>,
    pub lpg_consumer_id: Option<String>,
    pub data_sources: Option<String>,
    /// Extra custom fields (infinite extensibility)
    pub extra: Option<serde_json::Value>,
}

/// Search result from database
#[derive(Debug, Serialize)]
pub struct SearchResult {
    pub user_uid: i64,
    /// Global record id `(shard_no << 32) | user_uid`; safe across shards.
    pub gid: i64,
    /// Numeric shard number parsed from `part_<n>.db`.
    pub shard_no: u32,
    pub full_name: Option<String>,
    pub primary_mobile: Option<String>,
    pub alt_mobile: Option<String>,
    pub telecom_operator: Option<String>,
    pub village_city: Option<String>,
    pub state: Option<String>,
    pub pincode: Option<String>,
    pub father_name: Option<String>,
    pub pan_number: Option<String>,
    pub aadhaar_id: Option<String>,
    /// Kept for API compatibility; raw ZSTD bytes are never sent to the UI.
    #[serde(skip_serializing)]
    pub zstd_payload: Option<Vec<u8>>,
}
