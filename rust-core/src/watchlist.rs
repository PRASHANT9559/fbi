//! Watchlist Engine — Tripwire collision detection

use anyhow::{Result, anyhow};
use serde_json::json;
use std::collections::HashSet;

/// Watchlist Engine — collision detection when searching
pub struct WatchlistEngine {
    watchlist: HashSet<String>,
}

impl WatchlistEngine {
    pub fn new() -> Self {
        WatchlistEngine {
            watchlist: HashSet::new(),
        }
    }

    /// Add entry to watchlist
    pub fn add_entry(&mut self, identifier: String, tag: String) {
        let _ = tag;
        self.watchlist.insert(identifier);
    }

    /// Check if any node in graph matches watchlist
    pub fn check_collision(&self, node_ids: &[String]) -> Result<String> {
        let collisions: Vec<String> = node_ids.iter()
            .filter(|id| self.watchlist.contains(id))
            .cloned()
            .collect();

        let response = json!({
            "watchlist_size": self.watchlist.len(),
            "collisions": collisions,
            "collision_count": collisions.len(),
            "alert": if !collisions.is_empty() {
                format!("{} watchlist collision(s) detected", collisions.len())
            } else {
                "No collisions".to_string()
            }
        });

        Ok(response.to_string())
    }

    /// Check single node against watchlist
    pub fn check_single(&self, identifier: &str) -> bool {
        self.watchlist.contains(identifier)
    }
}

impl Default for WatchlistEngine {
    fn default() -> Self {
        Self::new()
    }
}
