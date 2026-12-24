//! P2P sync — no fake success and no false encryption/transport claims.

use anyhow::{Result, anyhow};

pub struct P2pSync;

impl P2pSync {
    pub fn sync(_peer_id: &str, _data: &str) -> Result<String> {
        Err(anyhow!("P2P sync unavailable: no WiFi Direct transport is connected"))
    }

    pub fn discover_peers() -> Result<String> {
        Err(anyhow!("Peer discovery unavailable: no NSD/WiFi Direct service is connected"))
    }

    pub fn resolve_conflicts(_local: &str, _remote: &str) -> Result<String> {
        Err(anyhow!("CRDT merge unavailable: no synchronised data store is connected"))
    }
}
