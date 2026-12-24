//! Anomaly detection — no invented cases.
//!
//! A detector may only report an anomaly derived from real rows. Until the
//! rules are connected to DatabaseManager, the module reports Unavailable.

use anyhow::{Result, anyhow};

pub struct AnomalyDetector;

impl AnomalyDetector {
    pub fn detect_all() -> Result<String> {
        Err(anyhow!(
            "Anomaly detection unavailable: no rules are connected to the real database"
        ))
    }

    pub fn detect_number_hoarding(_min_sim_count: usize) -> Result<String> {
        Err(anyhow!("Anomaly detection unavailable"))
    }

    pub fn detect_address_impossible() -> Result<String> {
        Err(anyhow!("Anomaly detection unavailable"))
    }

    pub fn detect_identity_rotation() -> Result<String> {
        Err(anyhow!("Anomaly detection unavailable"))
    }

    pub fn detect_hub_address() -> Result<String> {
        Err(anyhow!("Anomaly detection unavailable"))
    }
}
