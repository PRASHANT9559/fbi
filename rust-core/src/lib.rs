//! FBI Intelligence App — Rust Native Engine (libdb_core.so)
//!
//! Truth rules:
//!  * Search, profile, graph and edits are backed by the real SQLite shards.
//!  * A missing shard / record / feature returns an error. It never returns a
//!    fabricated record, score, "success" flag or hardcoded metric.
//!  * All JNI symbols are retained so no UI module is broken; modules without a
//!    real data source answer `Unavailable`.

mod anomaly_detector;
mod cdr_analyzer;
mod database;
mod ffi;
mod financial_engine;
mod graph_resolver;
mod p2p_sync;
mod predictive_links;
mod search_engine;
mod security_engine;
mod watchlist;
mod zstd_codec;

use anyhow::{Result, anyhow};
use jni::JNIEnv;
use jni::objects::{JClass, JString};
use jni::sys::{jboolean, jbyteArray, jdouble, jfloat, jint, jlong, jstring};
use serde_json::json;
use std::sync::{Arc, RwLock};

use crate::database::DatabaseManager;
use crate::graph_resolver::GraphResolver;
use crate::search_engine::SearchEngine;

pub use crate::database::SearchResult;
pub use crate::search_engine::SearchEngine as SearchEngineExport;

/// One real, process-lifetime engine. The lock only guards the pointer:
/// [`with_db`] clones the `Arc` and releases the lock before running a query,
/// so a slow scan never serialises unrelated engine calls. SQLite connections
/// are individually guarded inside the shard pool instead.
pub(crate) static ENGINE: RwLock<Option<Arc<DatabaseManager>>> = RwLock::new(None);
pub(crate) static ENGINE_SSD_PATH: RwLock<Option<String>> = RwLock::new(None);

pub(crate) fn with_db<F, T>(f: F) -> Result<T>
where
    F: FnOnce(&DatabaseManager) -> Result<T>,
{
    let engine = {
        let guard = ENGINE
            .read()
            .map_err(|e| anyhow!("Engine lock poisoned: {}", e))?;
        guard.as_ref().cloned()
    };
    let db = engine.ok_or_else(|| {
        anyhow!("Engine not initialized: call initEngine with a valid shard path")
    })?;
    f(&db)
}

fn read_string(env: &mut JNIEnv, value: JString) -> Result<String> {
    let java_str = env
        .get_string(value)
        .map_err(|e| anyhow!("Invalid string argument: {}", e))?;
    Ok(java_str.into())
}

/// Convert a Result<String> into a JNI string. Errors are explicit JSON with
/// `available: false` — never an empty or fake success value.
fn jni_json(env: &mut JNIEnv, result: Result<String>) -> jstring {
    let text = match result {
        Ok(value) => value,
        Err(error) => json!({
            "error": error.to_string(),
            "available": false,
            "source": "none"
        })
        .to_string(),
    };
    match env.new_string(text) {
        Ok(value) => value.into_inner(),
        Err(_) => std::ptr::null_mut(),
    }
}

pub(crate) fn unavailable(feature: &str) -> Result<String> {
    Err(anyhow!(
        "{} is unavailable: no real data source is connected for this module",
        feature
    ))
}

// ---------------------------------------------------------------------------
// Engine lifecycle
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_initEngine(
    mut env: JNIEnv,
    _class: JClass,
    ssd_path: JString,
) -> jboolean {
    let path = match read_string(&mut env, ssd_path) {
        Ok(path) => path,
        Err(e) => {
            log::error!("initEngine: {}", e);
            return 0;
        }
    };
    if path.trim().is_empty() {
        log::error!("initEngine: empty shard path");
        return 0;
    }

    match DatabaseManager::open_shards(&path) {
        Ok(db) => {
            log::info!("Engine initialised from {} ({} shards)", path, db.shard_count());
            match ENGINE.write() {
                Ok(mut guard) => *guard = Some(Arc::new(db)),
                Err(_) => return 0,
            }
            if let Ok(mut stored) = ENGINE_SSD_PATH.write() {
                *stored = Some(path);
            }
            1
        }
        Err(e) => {
            log::error!("initEngine failed: {}", e);
            0
        }
    }
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_shutdownEngine(
    _env: JNIEnv,
    _class: JClass,
) {
    if let Ok(mut guard) = ENGINE.write() {
        *guard = None;
    }
    if let Ok(mut stored) = ENGINE_SSD_PATH.write() {
        *stored = None;
    }
    log::info!("Engine shut down");
}

// ---------------------------------------------------------------------------
// REAL search and records
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_searchRecords(
    mut env: JNIEnv,
    _class: JClass,
    query: JString,
    limit: jint,
) -> jstring {
    let result = read_string(&mut env, query)
        .and_then(|q| with_db(|db| SearchEngine::search(db, &q, limit.max(0) as usize)));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_batchSearch(
    mut env: JNIEnv,
    _class: JClass,
    numbers_json: JString,
) -> jstring {
    let result = read_string(&mut env, numbers_json)
        .and_then(|json| with_db(|db| SearchEngine::batch_search(db, &json)));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_reverseSearch(
    mut env: JNIEnv,
    _class: JClass,
    field: JString,
    value: JString,
) -> jstring {
    let result = (|| -> Result<String> {
        let field = read_string(&mut env, field)?;
        let value = read_string(&mut env, value)?;
        with_db(|db| SearchEngine::reverse_search(db, &field, &value))
    })();
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_fuzzyMatch(
    mut env: JNIEnv,
    _class: JClass,
    query: JString,
    threshold: jfloat,
) -> jstring {
    let result = read_string(&mut env, query)
        .and_then(|q| with_db(|db| SearchEngine::fuzzy_match(db, &q, threshold as f64)));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_crossFieldSearch(
    mut env: JNIEnv,
    _class: JClass,
    tokens_json: JString,
) -> jstring {
    let result = read_string(&mut env, tokens_json)
        .and_then(|json| with_db(|db| SearchEngine::cross_field_search(db, &json)));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_getRecordById(
    mut env: JNIEnv,
    _class: JClass,
    user_uid: jlong,
) -> jstring {
    let result = with_db(|db| {
        db.get_record(user_uid)?
            .ok_or_else(|| anyhow!("No record found for user_uid {}", user_uid))
            .and_then(|value| {
                serde_json::to_string(&value).map_err(|e| anyhow!("Serialise record: {}", e))
            })
    });
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_saveOrUpdateRecord(
    mut env: JNIEnv,
    _class: JClass,
    user_json: JString,
) -> jlong {
    let result = (|| -> Result<i64> {
        let raw = read_string(&mut env, user_json)?;
        let record: serde_json::Value =
            serde_json::from_str(&raw).map_err(|e| anyhow!("Invalid record JSON: {}", e))?;
        let uid = record.get("user_uid").and_then(|v| v.as_i64());
        with_db(|db| db.save_record(uid, &record))
    })();
    match result {
        Ok(uid) => uid,
        Err(e) => {
            log::error!("saveOrUpdateRecord: {}", e);
            0
        }
    }
}

// ---------------------------------------------------------------------------
// Derived index lifecycle (rebuildable sidecar; base shards stay read-only)
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_buildSearchIndex(
    mut env: JNIEnv,
    _class: JClass,
    max_ms: jint,
) -> jstring {
    let result = with_db(|db| db.build_index(max_ms.max(0) as u64));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_searchIndexStatus(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    let result = with_db(|db| -> Result<String> { Ok(db.index_status().to_string()) });
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_resetSearchIndex(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    let result = with_db(|db| db.reset_index());
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_deleteRecord(
    _env: JNIEnv,
    _class: JClass,
    user_uid: jlong,
) -> jlong {
    match with_db(|db| db.delete_record(user_uid)) {
        Ok(gid) => gid,
        Err(error) => {
            log::error!("deleteRecord: {}", error);
            0
        }
    }
}

// ---------------------------------------------------------------------------
// REAL graph
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_getGraph(
    mut env: JNIEnv,
    _class: JClass,
    node_id: jlong,
    max_hops: jint,
) -> jstring {
    let result = with_db(|db| GraphResolver::get_graph(db, node_id, max_hops.max(0) as usize));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_detectCommunities(
    mut env: JNIEnv,
    _class: JClass,
) -> jstring {
    let result = with_db(|db| GraphResolver::detect_communities(db));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_getEgoNetwork(
    mut env: JNIEnv,
    _class: JClass,
    node_id: jlong,
    max_level: jint,
) -> jstring {
    let result = with_db(|db| GraphResolver::get_ego_network(db, node_id, max_level.max(0) as usize));
    jni_json(&mut env, result)
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_compareGraphs(
    mut env: JNIEnv,
    _class: JClass,
    _case_a_json: JString,
    _case_b_json: JString,
) -> jstring {
    jni_json(&mut env, unavailable("Graph comparison"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_getTemporalGraph(
    mut env: JNIEnv,
    _class: JClass,
    _node_id: jlong,
    _years_json: JString,
) -> jstring {
    jni_json(&mut env, unavailable("Temporal graph"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_getGraphScreenshot(
    mut env: JNIEnv,
    _class: JClass,
    _node_id: jlong,
) -> jbyteArray {
    match env.byte_array_from_slice(&[]) {
        Ok(array) => array.into_inner(),
        Err(_) => std::ptr::null_mut(),
    }
}

// ---------------------------------------------------------------------------
// Modules without a real source: explicit Unavailable, never fabricated data
// ---------------------------------------------------------------------------

macro_rules! unavailable_json_fn {
    ($fn_name:ident, $label:expr) => {
        #[no_mangle]
        pub extern "system" fn $fn_name(mut env: JNIEnv, _class: JClass) -> jstring {
            jni_json(&mut env, unavailable($label))
        }
    };
}

unavailable_json_fn!(Java_com_fbi_ui_bridge_RustBridge_detectAnomalies, "Anomaly detection");
unavailable_json_fn!(Java_com_fbi_ui_bridge_RustBridge_detectMoneyMules, "Money-mule detection");
unavailable_json_fn!(Java_com_fbi_ui_bridge_RustBridge_findBenamiNetworks, "Benami analysis");
unavailable_json_fn!(Java_com_fbi_ui_bridge_RustBridge_multiBankLinkMap, "Bank link mapping");
unavailable_json_fn!(Java_com_fbi_ui_bridge_RustBridge_gstPanCrossRef, "GST/PAN cross-reference");
unavailable_json_fn!(Java_com_fbi_ui_bridge_RustBridge_tamperCheck, "Tamper detection");

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_predictLinks(
    _env: JNIEnv,
    _class: JClass,
    _node_a: jlong,
    _node_b: jlong,
) -> jfloat {
    0.0
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_duplicateProbability(
    _env: JNIEnv,
    _class: JClass,
    _id_a: jlong,
    _id_b: jlong,
) -> jfloat {
    0.0
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_runFaceDetect(
    mut env: JNIEnv,
    _class: JClass,
    _image_bytes: jbyteArray,
) -> jstring {
    jni_json(&mut env, unavailable("Face recognition"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_runNer(
    mut env: JNIEnv,
    _class: JClass,
    _text: JString,
) -> jstring {
    jni_json(&mut env, unavailable("Named entity recognition"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_analyzeCdr(
    mut env: JNIEnv,
    _class: JClass,
    _csv_path: JString,
) -> jstring {
    jni_json(&mut env, unavailable("CDR analysis"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_detectSimSwap(
    mut env: JNIEnv,
    _class: JClass,
    _mobile: JString,
) -> jstring {
    jni_json(&mut env, unavailable("SIM-swap detection"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_traceImei(
    mut env: JNIEnv,
    _class: JClass,
    _imei: JString,
) -> jstring {
    jni_json(&mut env, unavailable("IMEI tracing"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_flowUpi(
    mut env: JNIEnv,
    _class: JClass,
    _transactions_json: JString,
) -> jstring {
    jni_json(&mut env, unavailable("UPI flow analysis"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_correlateUsernames(
    mut env: JNIEnv,
    _class: JClass,
    _username: JString,
) -> jstring {
    jni_json(&mut env, unavailable("Username correlation"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_breachLookup(
    mut env: JNIEnv,
    _class: JClass,
    _email: JString,
) -> jstring {
    jni_json(&mut env, unavailable("Breach lookup"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_trackDeviceFingerprint(
    mut env: JNIEnv,
    _class: JClass,
    _person_id: jlong,
) -> jstring {
    jni_json(&mut env, unavailable("Device fingerprint tracking"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_setupGeofence(
    mut env: JNIEnv,
    _class: JClass,
    _center: JString,
    _radius_m: jint,
) -> jstring {
    jni_json(&mut env, unavailable("Geofencing"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_proximityAlert(
    mut env: JNIEnv,
    _class: JClass,
    _suspect_a: jlong,
    _suspect_b: jlong,
) -> jstring {
    jni_json(&mut env, unavailable("Proximity alert"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_voiceToText(
    mut env: JNIEnv,
    _class: JClass,
    _audio_bytes: jbyteArray,
) -> jstring {
    jni_json(&mut env, unavailable("Voice-to-text"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_syncP2p(
    mut env: JNIEnv,
    _class: JClass,
    _peer_id: JString,
    _data: JString,
) -> jstring {
    jni_json(&mut env, unavailable("P2P sync"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_checkUserRole(
    mut env: JNIEnv,
    _class: JClass,
    _user_id: JString,
) -> jstring {
    jni_json(&mut env, unavailable("Role-based access control"))
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_generateEncryptedQr(
    mut env: JNIEnv,
    _class: JClass,
    _record_id: jlong,
) -> jbyteArray {
    log::warn!("generateEncryptedQr: no Keystore key is configured");
    match env.byte_array_from_slice(&[]) {
        Ok(array) => array.into_inner(),
        Err(_) => std::ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_decryptEncryptedQr(
    mut env: JNIEnv,
    _class: JClass,
    _qr_bytes: jbyteArray,
) -> jstring {
    jni_json(&mut env, unavailable("Encrypted QR exchange"))
}

// Boolean-returning features report actual failure, never fabricated success.
macro_rules! unavailable_bool_fn {
    ($fn_name:ident, $label:expr) => {
        #[no_mangle]
        pub extern "system" fn $fn_name(
            _env: JNIEnv,
            _class: JClass,
            _arg: jint,
        ) -> jboolean {
            log::warn!("{} unavailable", $label);
            0
        }
    };
}

unavailable_bool_fn!(Java_com_fbi_ui_bridge_RustBridge_selfDestructTimer, "Self-destruct timer");
unavailable_bool_fn!(Java_com_fbi_ui_bridge_RustBridge_deadMansSwitch, "Dead-man's switch");

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_gpsPinDrop(
    _env: JNIEnv,
    _class: JClass,
    _lat: jdouble,
    _lng: jdouble,
    _record_id: jlong,
) -> jboolean {
    log::warn!("GPS pin drop unavailable: no location service is connected");
    0
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_steganographyUnlock(
    _env: JNIEnv,
    _class: JClass,
    _secret_code: JString,
) -> jboolean {
    log::warn!("Steganography unlock unavailable: no secret is stored");
    0
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_logActivity(
    _env: JNIEnv,
    _class: JClass,
    _action: JString,
    _user_id: JString,
    _detail: JString,
) -> jboolean {
    0
}

#[no_mangle]
pub extern "system" fn Java_com_fbi_ui_bridge_RustBridge_assignTask(
    _env: JNIEnv,
    _class: JClass,
    _case_id: jlong,
    _assignee: JString,
) -> jboolean {
    0
}
