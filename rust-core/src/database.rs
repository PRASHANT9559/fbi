//! Database Module — SQLite Hybrid Schema Operations
//!
//! Base shards (`part_*.db`) are licensed read-only sources. The engine keeps
//! two sidecar files next to them: a rebuildable derived index
//! (`fbi_search_index.db`) and a durable write overlay (`fbi_delta.db`).
//!
//! The module is split by topic so each file stays small and reviewable:
//!  * `gid`            — global ids, shard discovery and lazy LRU pool
//!  * `types`          — public payload/result types
//!  * `schema`         — sidecar schemas and open helpers
//!  * `keys`           — exact-key normalisation and matching helpers
//!  * `manifest`       — shard manifest sync and index invalidation
//!  * `delta`          — durable overlay reads/writes and tombstones
//!  * `index_build`    — resumable derived-index build, status and reset
//!  * `search_support` — tokenising, FTS query building and fuzzy expansion
//!  * `search_exact`   — mobile/WhatsApp exact search
//!  * `search_text`    — word FTS search with prefix/fuzzy expansion
//!  * `search_reverse` — address/identifier reverse search
//!  * `read`           — record loading with overlay precedence
//!  * `write`          — save/delete in the overlay
//!  * `graph`          — relationship edges and record counts

mod delta;
mod gid;
mod graph;
mod index_build;
mod index_rows;
mod keys;
mod manifest;
mod read;
mod schema;
mod search_exact;
mod search_reverse;
mod search_support;
mod search_text;
mod types;
mod write;

use crate::zstd_codec::ZstdCodec;
use anyhow::{Result, anyhow};
use rusqlite::Connection;
use std::path::Path;
use std::sync::Mutex;

pub use gid::{decode_gid, encode_gid};
pub use types::{FlexiblePayload, SearchResult};

use gid::{ShardEntry, ShardPool, discover_shards};
use schema::{open_sidecar_delta, open_sidecar_index};

/// Maximum number of SQLite shard connections kept open in the LRU pool.
/// Large deployments can have hundreds of shard files; opening every file at
/// once exhausts mobile file descriptors and per-connection page caches.
const MAX_OPEN_SHARDS: usize = 16;

/// Per-connection page cache (KiB, negative = KiB). Deliberately small because
/// up to `MAX_OPEN_SHARDS` connections may be resident at the same time.
const SHARD_CACHE_KIB: i64 = -8192;

/// Sidecar file names and schema versions.
const INDEX_FILE_NAME: &str = "fbi_search_index.db";
const DELTA_FILE_NAME: &str = "fbi_delta.db";
const INDEX_SCHEMA_VERSION: &str = "1";
const DELTA_SCHEMA_VERSION: &str = "1";
const INDEX_BUILD_BATCH_ROWS: usize = 2000;

/// Database Manager — dynamic shard discovery + lazy LRU connection pool,
/// plus the rebuildable derived index and durable delta overlay sidecars.
pub struct DatabaseManager {
    pool: Mutex<ShardPool>,
    zstd: ZstdCodec,
    /// Derived index connection (`fbi_search_index.db`). `None` when the
    /// directory is not writable or the sidecar could not be opened; searches
    /// then fall back to the base shards.
    index: Option<Mutex<Connection>>,
    /// Durable overlay connection (`fbi_delta.db`). `None` disables writes.
    delta: Option<Mutex<Connection>>,
    ssd_path: String,
}

impl DatabaseManager {
    /// Discover `part_*.db` shards under `ssd_path` and prepare a lazy LRU
    /// pool. Only the first shard is opened during initialisation to verify
    /// the directory is usable; the rest open on demand.
    pub fn open_shards(ssd_path: &str) -> Result<Self> {
        let entries = discover_shards(ssd_path)?;
        let shard_count = entries.len();
        let first_shard = entries[0].shard_no;
        let mut pool = ShardPool::new(entries, MAX_OPEN_SHARDS);
        {
            let shared = pool.connection(0)?;
            let conn = shared
                .lock()
                .map_err(|e| anyhow!("Shard connection lock poisoned: {}", e))?;
            let one: i64 = conn.query_row("SELECT 1", [], |row| row.get(0))?;
            if one != 1 {
                return Err(anyhow!("Shard sanity check failed"));
            }
        }

        let dir = Path::new(ssd_path);
        let index = open_sidecar_index(dir);
        let delta = open_sidecar_delta(dir);

        let db = DatabaseManager {
            pool: Mutex::new(pool),
            zstd: ZstdCodec::new(),
            index: index.map(Mutex::new),
            delta: delta.map(Mutex::new),
            ssd_path: ssd_path.to_string(),
        };
        if let Err(error) = db.sync_manifest() {
            log::warn!("Derived index manifest sync failed: {}", error);
        }

        log::info!(
            "DatabaseManager: {} shards discovered from {} (first shard no {}, lazy LRU pool max {}, derived index: {}, delta overlay: {})",
            shard_count,
            ssd_path,
            first_shard,
            MAX_OPEN_SHARDS,
            if db.index.is_some() { "ready" } else { "unavailable" },
            if db.delta.is_some() { "ready" } else { "unavailable" }
        );
        Ok(db)
    }

    pub fn shard_count(&self) -> usize {
        self.pool.lock().map(|pool| pool.shard_count()).unwrap_or(0)
    }

    fn shard_no(&self, index: usize) -> Option<u32> {
        self.pool.lock().ok().and_then(|pool| pool.shard_no(index))
    }

    /// Snapshot of discovered shards with their pool index.
    fn shard_entries(&self) -> Vec<(usize, ShardEntry)> {
        self.pool
            .lock()
            .map(|pool| pool.entries.iter().cloned().enumerate().collect())
            .unwrap_or_default()
    }

    fn shard_index_of(&self, shard_no: u32) -> Option<usize> {
        self.pool.lock().ok().and_then(|pool| pool.index_of(shard_no))
    }

    fn with_shard<T, F>(&self, index: usize, f: F) -> Result<T>
    where
        F: FnOnce(&Connection) -> Result<T>,
    {
        let shared = {
            let mut pool = self
                .pool
                .lock()
                .map_err(|e| anyhow!("Shard pool lock poisoned: {}", e))?;
            pool.connection(index)?
        };
        let conn = shared
            .lock()
            .map_err(|e| anyhow!("Shard connection lock poisoned: {}", e))?;
        f(&conn)
    }
}

impl Default for DatabaseManager {
    fn default() -> Self {
        // This won't actually open shards — use open_shards instead
        panic!("Use DatabaseManager::open_shards() instead of Default");
    }
}
