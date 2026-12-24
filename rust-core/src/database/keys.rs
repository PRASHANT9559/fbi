//! Exact-key normalisation and record-matching helpers.
//!
//! The derived index stores one row per `(kind, normalized key, gid)` so
//! identifiers, phones and place names resolve through a B-tree instead of
//! wide LIKE scans. The same normalisation is applied to overlay records.

use serde_json::Value;
use std::collections::HashSet;

use super::gid::decode_gid;
use super::types::SearchResult;

/// Normalized exact-key kinds and the columns that can produce them.
pub(super) const EXACT_KEY_FIELDS: &[(&str, &[&str])] = &[
    ("mobile", &["primary_mobile", "alt_mobile", "whatsapp_number"]),
    ("email", &["primary_email", "alt_email"]),
    ("pincode", &["pincode"]),
    ("pan", &["pan_number"]),
    ("aadhaar", &["aadhaar_id"]),
    ("voter", &["voter_epic_no"]),
    ("dl", &["driving_license_no"]),
    ("passport", &["passport_no"]),
    ("ration", &["ration_card_no"]),
    ("uan", &["uan_epfo_no"]),
    ("abha", &["abha_health_id"]),
    ("gstin", &["gstin_number"]),
    ("ifsc", &["ifsc_code"]),
    ("vehicle", &["vehicle_rc_numbers"]),
    ("name", &["full_name"]),
    ("city", &["village_city"]),
    ("state", &["state"]),
    ("district", &["district"]),
];

/// Split comma/semicolon/pipe separated multi-value columns.
pub(super) fn split_multi_values(raw: &str) -> Vec<&str> {
    raw.split(|c| matches!(c, ',' | ';' | '|'))
        .map(str::trim)
        .filter(|part| !part.is_empty())
        .collect()
}

fn digits_only(raw: &str) -> String {
    raw.chars().filter(|c| c.is_ascii_digit()).collect()
}

fn alnum_upper(raw: &str) -> String {
    raw.chars()
        .filter(|c| c.is_ascii_alphanumeric())
        .map(|c| c.to_ascii_uppercase())
        .collect()
}

fn alnum_lower(raw: &str) -> String {
    raw.chars()
        .filter(|c| c.is_ascii_alphanumeric())
        .map(|c| c.to_ascii_lowercase())
        .collect()
}

fn collapse_lower(raw: &str) -> String {
    raw.split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
        .to_lowercase()
}

fn normalize_phone(raw: &str) -> Option<String> {
    let mut digits = digits_only(raw);
    if digits.len() == 13 && digits.starts_with("091") {
        digits = digits[3..].to_string();
    } else if digits.len() >= 12 && digits.starts_with("0091") {
        digits = digits[4..].to_string();
    } else if digits.len() == 12 && digits.starts_with("91") {
        digits = digits[2..].to_string();
    } else if digits.len() == 11 && digits.starts_with('0') {
        digits = digits[1..].to_string();
    }
    if digits.len() < 7 || digits.len() > 15 {
        return None;
    }
    Some(digits)
}

/// Normalise `raw` for an exact-key lookup of `kind`. Returns `None` when the
/// input does not look complete enough for an exact key; callers then fall
/// back to the guaranteed-recall scan path.
pub(super) fn normalize_exact_key(kind: &str, raw: &str) -> Option<String> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return None;
    }
    match kind {
        "mobile" => normalize_phone(trimmed),
        "email" => {
            let value = trimmed.to_lowercase();
            if value.contains('@') && !value.chars().any(char::is_whitespace) {
                Some(value)
            } else {
                None
            }
        }
        "pincode" => {
            let digits = digits_only(trimmed);
            (digits.len() == 6).then_some(digits)
        }
        "pan" => {
            let value = alnum_upper(trimmed);
            (value.len() == 10).then_some(value)
        }
        "aadhaar" => {
            let digits = digits_only(trimmed);
            (digits.len() == 12).then_some(digits)
        }
        "voter" | "dl" | "passport" | "ration" => {
            let value = alnum_upper(trimmed);
            (value.len() >= 6).then_some(value)
        }
        "uan" => {
            let digits = digits_only(trimmed);
            (digits.len() == 12).then_some(digits)
        }
        "abha" => {
            let value = alnum_lower(trimmed);
            (value.len() >= 10).then_some(value)
        }
        "gstin" => {
            let value = alnum_upper(trimmed);
            (value.len() == 15).then_some(value)
        }
        "ifsc" => {
            let value = alnum_upper(trimmed);
            (value.len() == 11).then_some(value)
        }
        "vehicle" => {
            let value = alnum_upper(trimmed);
            (value.len() >= 6).then_some(value)
        }
        "name" | "city" | "state" | "district" => {
            let value = collapse_lower(trimmed);
            if value.is_empty() { None } else { Some(value) }
        }
        _ => None,
    }
}

/// Raw string spellings a phone number may have in base shard columns.
pub(super) fn phone_query_variants(raw: &str) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    let mut push = |value: String| {
        if !value.is_empty() && !out.contains(&value) {
            out.push(value);
        }
    };
    let trimmed = raw.trim();
    push(trimmed.to_string());
    let digits = digits_only(trimmed);
    push(digits.clone());
    if let Some(normalized) = normalize_phone(trimmed) {
        push(normalized.clone());
        push(format!("0{}", normalized));
        push(format!("91{}", normalized));
        push(format!("+91{}", normalized));
    }
    if digits.len() == 10 {
        push(format!("0{}", digits));
        push(format!("91{}", digits));
        push(format!("+91{}", digits));
    }
    out
}

fn value_text(value: &Value) -> Option<String> {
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
        Value::Array(items) => {
            let joined = items.iter().filter_map(value_text).collect::<Vec<_>>().join(" ");
            if joined.is_empty() { None } else { Some(joined) }
        }
        _ => None,
    }
}

pub(super) fn record_text(record: &Value, field: &str) -> Option<String> {
    record.get(field).and_then(value_text)
}

/// All text values of a field, expanded across multi-value separators/arrays.
pub(super) fn record_field_values(record: &Value, field: &str) -> Vec<String> {
    let Some(value) = record.get(field) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    collect_values(value, &mut out);
    out
}

pub(super) fn value_strings(value: &Value) -> Vec<String> {
    let mut out = Vec::new();
    collect_values(value, &mut out);
    out
}

fn collect_values(value: &Value, out: &mut Vec<String>) {
    match value {
        Value::String(text) => {
            for part in split_multi_values(text) {
                out.push(part.to_string());
            }
        }
        Value::Number(number) => out.push(number.to_string()),
        Value::Bool(flag) => out.push(flag.to_string()),
        Value::Array(items) => {
            for item in items {
                collect_values(item, out);
            }
        }
        _ => {}
    }
}

pub(super) fn record_matches_mobile(record: &Value, key: &str) -> bool {
    for field in ["primary_mobile", "alt_mobile", "whatsapp_number"] {
        for value in record_field_values(record, field) {
            if normalize_exact_key("mobile", &value).as_deref() == Some(key) {
                return true;
            }
        }
    }
    false
}

fn reverse_fields(field: &str) -> &'static [&'static str] {
    match field {
        "address" => &["street_locality", "village_city", "district", "state", "pincode"],
        "father" => &["father_name"],
        "email" => &["primary_email", "alt_email"],
        "aadhaar" => &["aadhaar_id"],
        "pan" => &["pan_number"],
        "gstin" => &["gstin_number"],
        "vehicle" => &["vehicle_rc_numbers"],
        "pincode" => &["pincode"],
        "ifsc" => &["ifsc_code"],
        "upi" => &["upi_handles"],
        "ip" => &["last_known_ip"],
        _ => &[],
    }
}

pub(super) fn reverse_haystack(record: &Value, field: &str) -> String {
    let mut parts: Vec<String> = Vec::new();
    for name in reverse_fields(field) {
        if let Some(text) = record_text(record, name) {
            parts.push(text);
        }
    }
    parts.join(" ")
}

/// Exact-key kind for complete-looking reverse search values.
pub(super) fn reverse_exact_kind(field: &str, needle: &str) -> Option<&'static str> {
    match field {
        "email" => Some("email"),
        "aadhaar" => Some("aadhaar"),
        "pan" => Some("pan"),
        "gstin" => Some("gstin"),
        "ifsc" => Some("ifsc"),
        "pincode" => {
            let digits = digits_only(needle);
            (needle.trim().chars().all(|c| c.is_ascii_digit()) && digits.len() == 6)
                .then_some("pincode")
        }
        "vehicle" => normalize_exact_key("vehicle", needle).map(|_| "vehicle"),
        _ => None,
    }
}

pub(super) fn record_matches_reverse(
    record: &Value,
    field: &str,
    needle_lower: &str,
    exact: Option<(&str, &str)>,
) -> bool {
    if let Some((kind, key)) = exact {
        let mut exact_hit = false;
        'outer: for name in reverse_fields(field) {
            for value in record_field_values(record, name) {
                if normalize_exact_key(kind, &value).as_deref() == Some(key) {
                    exact_hit = true;
                    break 'outer;
                }
            }
        }
        if !exact_hit {
            return false;
        }
    }
    reverse_haystack(record, field)
        .to_lowercase()
        .contains(needle_lower)
}

pub(super) fn push_unique_result(
    results: &mut Vec<SearchResult>,
    seen: &mut HashSet<i64>,
    row: SearchResult,
) {
    if seen.insert(row.gid) {
        results.push(row);
    }
}

pub(super) fn search_result_from_record(record: &Value, gid: i64) -> SearchResult {
    let decoded = decode_gid(gid);
    let user_uid = record
        .get("user_uid")
        .and_then(|value| value.as_i64())
        .or_else(|| decoded.map(|(_, uid)| uid))
        .unwrap_or(0);
    let shard_no = decoded
        .map(|(shard_no, _)| shard_no)
        .or_else(|| {
            record
                .get("shard_no")
                .and_then(|value| value.as_u64())
                .map(|value| value as u32)
        })
        .unwrap_or(0);
    SearchResult {
        user_uid,
        gid,
        shard_no,
        full_name: record_text(record, "full_name"),
        primary_mobile: record_text(record, "primary_mobile"),
        alt_mobile: record_text(record, "alt_mobile"),
        telecom_operator: record_text(record, "telecom_operator"),
        village_city: record_text(record, "village_city"),
        state: record_text(record, "state"),
        pincode: record_text(record, "pincode"),
        father_name: record_text(record, "father_name"),
        pan_number: record_text(record, "pan_number"),
        aadhaar_id: record_text(record, "aadhaar_id"),
        zstd_payload: None,
    }
}

const SEARCHABLE_FIELDS: &[&str] = &[
    "full_name", "father_name", "mother_name", "spouse_name", "primary_mobile",
    "alt_mobile", "whatsapp_number", "truecaller_name", "primary_email", "alt_email",
    "street_locality", "village_city", "district", "state", "pincode", "pan_number",
    "aadhaar_id", "passport_no", "ration_card_no", "uan_epfo_no", "abha_health_id",
    "instagram_id", "facebook_url", "twitter_x_handle", "linkedin_url",
    "telegram_username", "voter_epic_no", "driving_license_no", "vehicle_rc_numbers",
    "upi_handles", "bank_name", "ifsc_code", "gstin_number", "company_organization",
    "device_model", "last_known_ip",
];

pub(super) fn searchable_text_from_record(record: &Value) -> String {
    let mut parts: Vec<String> = Vec::new();
    for field in SEARCHABLE_FIELDS {
        if let Some(text) = record_text(record, field) {
            parts.push(text);
        }
    }
    parts.join(" ")
}
