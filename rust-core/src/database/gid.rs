//! Global record ids, shard discovery and the lazy LRU shard pool.

use anyhow::{Result, anyhow};
use rusqlite::{Connection, OpenFlags};
use std::collections::{HashMap, VecDeque};
use std::fs;
use std::path::Path;
use std::sync::{Arc, Mutex};

use super::{SHARD_CACHE_KIB, MAX_OPEN_SHARDS};

/// Encode a shard-local `user_uid` into a collision-free global id:
/// `gid = (shard_no << 32) | user_uid`. `shard_no` is the numeric part of the
/// shard filename (`part_00001.db` -> 1), not the volatile list position.
pub fn encode_gid(shard_no: u32, user_uid: i64) -> i64 {
    ((shard_no as i64) << 32) | (user_uid & 0xFFFF_FFFF)
}

/// Decode a global id produced by [`encode_gid`]. Returns `None` for legacy
/// shard-local ids (which fit in 32 bits) and for invalid values.
pub fn decode_gid(gid: i64) -> Option<(u32, i64)> {
    if gid <= u32::MAX as i64 {
        return None;
    }
    let shard_no = (gid >> 32) as u32;
    let user_uid = gid & 0xFFFF_FFFF;
    if shard_no == 0 || user_uid <= 0 {
        return None;
    }
    Some((shard_no, user_uid))
}

#[derive(Clone, Debug)]
pub(super) struct ShardEntry {
    pub(super) shard_no: u32,
    pub(super) path: String,
}

/// Discover `part_*.db` shard files in the configured directory. Supports both
/// legacy `part_01.db` and 5-digit `part_00001.db` naming, without a fixed
/// shard count. Numeric shard numbers must be unique.
pub(super) fn discover_shards(ssd_path: &str) -> Result<Vec<ShardEntry>> {
    let dir = Path::new(ssd_path);
    if !dir.is_dir() {
        return Err(anyhow!("Shard directory not found: {}", ssd_path));
    }

    let mut entries: Vec<ShardEntry> = Vec::new();
    let read_dir = fs::read_dir(dir)
        .map_err(|e| anyhow!("Cannot read shard directory {}: {}", ssd_path, e))?;
    for item in read_dir {
        let item = item.map_err(|e| anyhow!("Cannot read shard directory entry: {}", e))?;
        let path = item.path();
        if !path.is_file() {
            continue;
        }
        let file_name = match path.file_name().and_then(|name| name.to_str()) {
            Some(name) => name,
            None => continue,
        };
        let stem = match file_name.strip_suffix(".db") {
            Some(stem) => stem,
            None => continue,
        };
        let digits = match stem.strip_prefix("part_") {
            Some(digits) => digits,
            None => continue,
        };
        if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
            continue;
        }
        let shard_no: u32 = digits
            .parse()
            .map_err(|_| anyhow!("Invalid shard number in {}", file_name))?;
        if shard_no == 0 || shard_no > 0x7FFF_FFFF {
            return Err(anyhow!("Invalid shard number in {}", file_name));
        }
        entries.push(ShardEntry {
            shard_no,
            path: path.to_string_lossy().into_owned(),
        });
    }

    if entries.is_empty() {
        return Err(anyhow!(
            "No shard files matching part_*.db found in {}",
            ssd_path
        ));
    }

    entries.sort_by(|a, b| a.shard_no.cmp(&b.shard_no).then(a.path.cmp(&b.path)));
    for pair in entries.windows(2) {
        if pair[0].shard_no == pair[1].shard_no {
            return Err(anyhow!(
                "Duplicate shard number {} ({} and {})",
                pair[0].shard_no,
                pair[0].path,
                pair[1].path
            ));
        }
    }
    Ok(entries)
}

/// Shared handle to one shard connection. The pool lock is held only long
/// enough to look up / open the handle; the per-shard lock then serialises
/// access to that SQLite connection. Queries on different shards proceed in
/// parallel instead of queueing behind one process-wide engine mutex.
type SharedConnection = Arc<Mutex<Connection>>;

/// Lazy LRU connection pool over the discovered shard files. A query opens a
/// shard on demand, and the least-recently-used handle is evicted from the
/// pool once the cap is reached. A connection still in use is kept alive by
/// its `Arc`, so eviction never closes a connection mid-query.
pub(super) struct ShardPool {
    pub(super) entries: Vec<ShardEntry>,
    max_open: usize,
    open: HashMap<usize, SharedConnection>,
    order: VecDeque<usize>,
}

impl ShardPool {
    pub(super) fn new(entries: Vec<ShardEntry>, max_open: usize) -> Self {
        Self {
            entries,
            max_open: max_open.max(1),
            open: HashMap::new(),
            order: VecDeque::new(),
        }
    }

    pub(super) fn shard_count(&self) -> usize {
        self.entries.len()
    }

    pub(super) fn shard_no(&self, index: usize) -> Option<u32> {
        self.entries.get(index).map(|entry| entry.shard_no)
    }

    pub(super) fn index_of(&self, shard_no: u32) -> Option<usize> {
        self.entries.iter().position(|entry| entry.shard_no == shard_no)
    }

    /// Return the shared connection for `index`, opening it on demand.
    pub(super) fn connection(&mut self, index: usize) -> Result<SharedConnection> {
        if index >= self.entries.len() {
            return Err(anyhow!("Shard index {} out of range", index));
        }
        if let Some(conn) = self.open.get(&index).cloned() {
            if let Some(position) = self.order.iter().position(|&i| i == index) {
                self.order.remove(position);
                self.order.push_back(index);
            }
            return Ok(conn);
        }

        while self.open.len() >= self.max_open {
            let Some(evict) = self.order.pop_front() else {
                break;
            };
            self.open.remove(&evict);
        }

        let entry = self.entries[index].clone();
        // Base shards are licensed read-only sources. Open read-only first so
        // the engine can never checkpoint/WAL-write the source files. Fall
        // back to read-write + `PRAGMA query_only` only when a read-only open
        // fails (e.g. an old WAL-mode shard on media that refuses RO WAL).
        let ro_flags = OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_NO_MUTEX;
        let conn = match Connection::open_with_flags(&entry.path, ro_flags) {
            Ok(conn) => conn,
            Err(ro_error) => {
                log::warn!(
                    "Read-only open failed for shard {} ({}): {}; retrying with query_only",
                    entry.shard_no,
                    entry.path,
                    ro_error
                );
                let rw_flags =
                    OpenFlags::SQLITE_OPEN_READ_WRITE | OpenFlags::SQLITE_OPEN_NO_MUTEX;
                Connection::open_with_flags(&entry.path, rw_flags).map_err(|e| {
                    anyhow!(
                        "Failed to open shard {} ({}): {} (read-only error: {})",
                        entry.shard_no,
                        entry.path,
                        e,
                        ro_error
                    )
                })?
            }
        };
        // Cache budget is intentionally small: up to MAX_OPEN_SHARDS handles
        // may stay resident, and 8 MiB each is a bounded ~128 MiB worst case.
        conn.execute_batch(&format!(
            "PRAGMA cache_size = {};
             PRAGMA temp_store = MEMORY;
             PRAGMA busy_timeout = 5000;
             PRAGMA query_only = ON;",
            SHARD_CACHE_KIB
        ))
        .map_err(|e| anyhow!("Failed to configure shard {}: {}", entry.shard_no, e))?;
        let shared = Arc::new(Mutex::new(conn));
        self.open.insert(index, shared.clone());
        self.order.push_back(index);
        Ok(shared)
    }
}
