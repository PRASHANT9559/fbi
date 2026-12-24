//! C-ABI surface for the Flutter client.
//!
//! The Kotlin client used the JNI symbols in `lib.rs`. A Flutter build cannot
//! call JNI symbols directly, so every operation used by Dart is also exported
//! here with plain C types. `dart:ffi` loads these from `libdb_core.so`.
//!
//! Rules are unchanged: real data or an explicit error — never a fake value.
//! Every export is wrapped in `catch_unwind` so a Rust panic becomes error JSON
//! / a failure return value instead of unwinding across the C ABI and aborting
//! the process.

use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_double, c_int, c_longlong};
use std::panic::{catch_unwind, AssertUnwindSafe};

use anyhow::{anyhow, Result};
use serde_json::json;

use crate::database::DatabaseManager;
use crate::graph_resolver::GraphResolver;
use crate::search_engine::SearchEngine;
use crate::security_engine::SecurityEngine;
use crate::{unavailable, with_db, ENGINE, ENGINE_SSD_PATH};

fn c_str(value: *const c_char) -> Result<String> {
    if value.is_null() {
        return Err(anyhow!("null string argument"));
    }
    let c = unsafe { CStr::from_ptr(value) };
    c.to_str()
        .map(|s| s.to_owned())
        .map_err(|e| anyhow!("invalid UTF-8 argument: {}", e))
}

/// Convert a `Result<String>` into an owned C string. The caller must release
/// it with `fbi_free_string`. Errors are explicit JSON (`available: false`).
fn c_json(result: Result<String>) -> *mut c_char {
    let text = match result {
        Ok(value) => value,
        Err(error) => json!({
            "error": error.to_string(),
            "available": false,
            "source": "none"
        })
        .to_string(),
    };
    match CString::new(text) {
        Ok(value) => value.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

fn panic_error_json() -> *mut c_char {
    c_json(Err(anyhow!("Native engine panic caught at FFI boundary")))
}

/// Run a C-ABI body and convert a Rust panic into explicit error JSON.
fn guard_json<F>(body: F) -> *mut c_char
where
    F: FnOnce() -> *mut c_char,
{
    match catch_unwind(AssertUnwindSafe(body)) {
        Ok(pointer) => pointer,
        Err(_) => {
            log::error!("Rust panic caught at FFI boundary");
            panic_error_json()
        }
    }
}

fn json_result<F>(body: F) -> *mut c_char
where
    F: FnOnce() -> Result<String>,
{
    guard_json(|| c_json(body()))
}

/// Run a value-returning C-ABI body; panics return `default`.
fn guard_value<T, F>(default: T, body: F) -> T
where
    F: FnOnce() -> T,
{
    match catch_unwind(AssertUnwindSafe(body)) {
        Ok(value) => value,
        Err(_) => {
            log::error!("Rust panic caught at FFI boundary");
            default
        }
    }
}

/// Run a void C-ABI body; panics are logged instead of unwinding into C.
fn guard_unit<F>(body: F)
where
    F: FnOnce(),
{
    if catch_unwind(AssertUnwindSafe(body)).is_err() {
        log::error!("Rust panic caught at FFI boundary");
    }
}

// ---------------------------------------------------------------------------
// Lifecycle
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn fbi_init_engine(ssd_path: *const c_char) -> c_int {
    guard_value(0, || {
        let path = match c_str(ssd_path) {
            Ok(path) => path,
            Err(error) => {
                log::error!("fbi_init_engine: {}", error);
                return 0;
            }
        };
        if path.trim().is_empty() {
            return 0;
        }
        match DatabaseManager::open_shards(&path) {
            Ok(db) => {
                log::info!(
                    "Engine initialised from {} ({} shards)",
                    path,
                    db.shard_count()
                );
                match ENGINE.write() {
                    Ok(mut guard) => *guard = Some(std::sync::Arc::new(db)),
                    Err(_) => return 0,
                }
                if let Ok(mut stored) = ENGINE_SSD_PATH.write() {
                    *stored = Some(path);
                }
                1
            }
            Err(error) => {
                log::error!("fbi_init_engine failed: {}", error);
                0
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn fbi_shutdown_engine() {
    guard_unit(|| {
        if let Ok(mut guard) = ENGINE.write() {
            *guard = None;
        }
        if let Ok(mut stored) = ENGINE_SSD_PATH.write() {
            *stored = None;
        }
    });
}

#[no_mangle]
pub extern "C" fn fbi_free_string(value: *mut c_char) {
    guard_unit(|| {
        if value.is_null() {
            return;
        }
        unsafe {
            let _ = CString::from_raw(value);
        }
    });
}

// ---------------------------------------------------------------------------
// Real search and records
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn fbi_search_records(query: *const c_char, limit: c_int) -> *mut c_char {
    json_result(|| {
        c_str(query)
            .and_then(|q| with_db(|db| SearchEngine::search(db, &q, limit.max(0) as usize)))
    })
}

#[no_mangle]
pub extern "C" fn fbi_batch_search(numbers_json: *const c_char) -> *mut c_char {
    json_result(|| {
        c_str(numbers_json)
            .and_then(|json| with_db(|db| SearchEngine::batch_search(db, &json)))
    })
}

#[no_mangle]
pub extern "C" fn fbi_reverse_search(field: *const c_char, value: *const c_char) -> *mut c_char {
    json_result(|| {
        let field = c_str(field)?;
        let value = c_str(value)?;
        with_db(|db| SearchEngine::reverse_search(db, &field, &value))
    })
}

#[no_mangle]
pub extern "C" fn fbi_fuzzy_match(query: *const c_char, threshold: c_double) -> *mut c_char {
    json_result(|| {
        c_str(query).and_then(|q| with_db(|db| SearchEngine::fuzzy_match(db, &q, threshold)))
    })
}

#[no_mangle]
pub extern "C" fn fbi_cross_field_search(tokens_json: *const c_char) -> *mut c_char {
    json_result(|| {
        c_str(tokens_json)
            .and_then(|json| with_db(|db| SearchEngine::cross_field_search(db, &json)))
    })
}

#[no_mangle]
pub extern "C" fn fbi_get_record(user_uid: c_longlong) -> *mut c_char {
    json_result(|| {
        with_db(|db| {
            db.get_record(user_uid)?
                .ok_or_else(|| anyhow!("No record found for user_uid {}", user_uid))
                .and_then(|value| {
                    serde_json::to_string(&value).map_err(|e| anyhow!("Serialise record: {}", e))
                })
        })
    })
}

#[no_mangle]
pub extern "C" fn fbi_save_record(user_json: *const c_char) -> c_longlong {
    guard_value(0, || {
        let result = (|| -> Result<i64> {
            let raw = c_str(user_json)?;
            let record: serde_json::Value =
                serde_json::from_str(&raw).map_err(|e| anyhow!("Invalid record JSON: {}", e))?;
            let uid = record.get("user_uid").and_then(|v| v.as_i64());
            with_db(|db| db.save_record(uid, &record))
        })();
        match result {
            Ok(uid) => uid,
            Err(error) => {
                log::error!("fbi_save_record: {}", error);
                0
            }
        }
    })
}

// ---------------------------------------------------------------------------
// Derived index lifecycle (rebuildable sidecar; base shards stay read-only)
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn fbi_build_search_index(max_ms: c_int) -> *mut c_char {
    json_result(|| with_db(|db| db.build_index(max_ms.max(0) as u64)))
}

#[no_mangle]
pub extern "C" fn fbi_search_index_status() -> *mut c_char {
    json_result(|| {
        with_db(|db| -> Result<String> { Ok(db.index_status().to_string()) })
    })
}

#[no_mangle]
pub extern "C" fn fbi_reset_search_index() -> *mut c_char {
    json_result(|| with_db(|db| db.reset_index()))
}

#[no_mangle]
pub extern "C" fn fbi_delete_record(user_uid: c_longlong) -> c_longlong {
    guard_value(0, || {
        match with_db(|db| db.delete_record(user_uid)) {
            Ok(gid) => gid,
            Err(error) => {
                log::error!("fbi_delete_record: {}", error);
                0
            }
        }
    })
}

// ---------------------------------------------------------------------------
// Real graph
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn fbi_get_graph(node_id: c_longlong, max_hops: c_int) -> *mut c_char {
    json_result(|| with_db(|db| GraphResolver::get_graph(db, node_id, max_hops.max(0) as usize)))
}

#[no_mangle]
pub extern "C" fn fbi_detect_communities() -> *mut c_char {
    json_result(|| with_db(|db| GraphResolver::detect_communities(db)))
}

#[no_mangle]
pub extern "C" fn fbi_get_ego_network(node_id: c_longlong, max_level: c_int) -> *mut c_char {
    json_result(|| {
        with_db(|db| GraphResolver::get_ego_network(db, node_id, max_level.max(0) as usize))
    })
}

// ---------------------------------------------------------------------------
// Modules without a real source: explicit Unavailable, never fabricated data
// ---------------------------------------------------------------------------

macro_rules! unavailable_json0 {
    ($name:ident, $label:expr) => {
        #[no_mangle]
        pub extern "C" fn $name() -> *mut c_char {
            json_result(|| unavailable($label))
        }
    };
}

macro_rules! unavailable_json1 {
    ($name:ident, $label:expr) => {
        #[no_mangle]
        pub extern "C" fn $name(_arg: *const c_char) -> *mut c_char {
            let _ = _arg;
            json_result(|| unavailable($label))
        }
    };
}

unavailable_json1!(fbi_analyze_cdr, "CDR analysis");
unavailable_json1!(fbi_detect_sim_swap, "SIM-swap detection");
unavailable_json1!(fbi_trace_imei, "IMEI tracing");
unavailable_json1!(fbi_flow_upi, "UPI flow analysis");
unavailable_json1!(fbi_correlate_usernames, "Username correlation");
unavailable_json1!(fbi_breach_lookup, "Breach lookup");
unavailable_json0!(fbi_detect_anomalies, "Anomaly detection");
unavailable_json0!(fbi_detect_money_mules, "Money-mule detection");
unavailable_json0!(fbi_find_benami_networks, "Benami analysis");
unavailable_json0!(fbi_multi_bank_link_map, "Bank link mapping");
unavailable_json0!(fbi_gst_pan_cross_ref, "GST/PAN cross-reference");

/// Real engine answer: the security engine reports no integrity provider is
/// connected (`available: false`, `status: "unavailable"`, `secure: null`).
#[no_mangle]
pub extern "C" fn fbi_tamper_check() -> *mut c_char {
    json_result(SecurityEngine::tamper_check)
}

#[no_mangle]
pub extern "C" fn fbi_get_temporal_graph(_node_id: c_longlong, _years_json: *const c_char) -> *mut c_char {
    json_result(|| unavailable("Temporal graph"))
}

#[no_mangle]
pub extern "C" fn fbi_compare_graphs(_case_a: *const c_char, _case_b: *const c_char) -> *mut c_char {
    json_result(|| unavailable("Graph comparison"))
}

#[no_mangle]
pub extern "C" fn fbi_predict_links(_node_a: c_longlong, _node_b: c_longlong) -> f32 {
    guard_value(0.0, || 0.0)
}

#[no_mangle]
pub extern "C" fn fbi_duplicate_probability(_id_a: c_longlong, _id_b: c_longlong) -> f32 {
    guard_value(0.0, || 0.0)
}

#[no_mangle]
pub extern "C" fn fbi_run_face_detect(_image: *const u8, _len: usize) -> *mut c_char {
    json_result(|| unavailable("Face recognition"))
}

#[no_mangle]
pub extern "C" fn fbi_run_ner(_text: *const c_char) -> *mut c_char {
    json_result(|| unavailable("Named entity recognition"))
}

#[no_mangle]
pub extern "C" fn fbi_track_device_fingerprint(_person_id: c_longlong) -> *mut c_char {
    json_result(|| unavailable("Device fingerprint tracking"))
}

#[no_mangle]
pub extern "C" fn fbi_setup_geofence(_center: *const c_char, _radius_m: c_int) -> *mut c_char {
    json_result(|| unavailable("Geofencing"))
}

#[no_mangle]
pub extern "C" fn fbi_proximity_alert(_suspect_a: c_longlong, _suspect_b: c_longlong) -> *mut c_char {
    json_result(|| unavailable("Proximity alert"))
}

#[no_mangle]
pub extern "C" fn fbi_voice_to_text(_audio: *const u8, _len: usize) -> *mut c_char {
    json_result(|| unavailable("Voice-to-text"))
}

#[no_mangle]
pub extern "C" fn fbi_gps_pin_drop(_lat: c_double, _lng: c_double, _record_id: c_longlong) -> c_int {
    guard_value(0, || 0)
}

#[no_mangle]
pub extern "C" fn fbi_sync_p2p(_peer_id: *const c_char, _data: *const c_char) -> *mut c_char {
    json_result(|| unavailable("P2P sync"))
}

#[no_mangle]
pub extern "C" fn fbi_check_user_role(_user_id: *const c_char) -> *mut c_char {
    json_result(|| unavailable("Role-based access control"))
}

#[no_mangle]
pub extern "C" fn fbi_log_activity(
    _action: *const c_char,
    _user_id: *const c_char,
    _detail: *const c_char,
) -> c_int {
    guard_value(0, || 0)
}

#[no_mangle]
pub extern "C" fn fbi_assign_task(_case_id: c_longlong, _assignee: *const c_char) -> c_int {
    guard_value(0, || 0)
}

#[no_mangle]
pub extern "C" fn fbi_self_destruct_timer(_days: c_int) -> c_int {
    guard_value(0, || 0)
}

#[no_mangle]
pub extern "C" fn fbi_dead_mans_switch(_days: c_int) -> c_int {
    guard_value(0, || 0)
}

#[no_mangle]
pub extern "C" fn fbi_steganography_unlock(_secret_code: *const c_char) -> c_int {
    guard_value(0, || 0)
}

#[no_mangle]
pub extern "C" fn fbi_generate_encrypted_qr(
    _record_id: c_longlong,
    out_len: *mut usize,
) -> *mut u8 {
    match catch_unwind(AssertUnwindSafe(|| {
        if !out_len.is_null() {
            unsafe {
                *out_len = 0;
            }
        }
        std::ptr::null_mut()
    })) {
        Ok(pointer) => pointer,
        Err(_) => {
            log::error!("Rust panic caught at FFI boundary");
            if !out_len.is_null() {
                unsafe {
                    *out_len = 0;
                }
            }
            std::ptr::null_mut()
        }
    }
}

#[no_mangle]
pub extern "C" fn fbi_decrypt_encrypted_qr(_qr: *const u8, _len: usize) -> *mut c_char {
    json_result(|| unavailable("Encrypted QR exchange"))
}
