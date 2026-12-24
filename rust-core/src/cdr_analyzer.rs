//! CDR / SIM / IMEI analysis — honest Unavailable until a real source is wired.
//! A CDR verdict must never be derived from a hardcoded timeline.

use anyhow::{Result, anyhow};

pub struct CdrAnalyzer;

impl CdrAnalyzer {
    pub fn analyze(_csv_path: &str) -> Result<String> {
        Err(anyhow!("CDR analysis unavailable: no real CDR source is connected"))
    }

    pub fn detect_sim_swap(_mobile: &str) -> Result<String> {
        Err(anyhow!("SIM-swap detection unavailable: no operator history is connected"))
    }

    pub fn trace_imei(_imei: &str) -> Result<String> {
        Err(anyhow!("IMEI tracing unavailable: no device history is connected"))
    }

    pub fn tower_location(_cell_id: &str) -> Result<String> {
        Err(anyhow!("Tower lookup unavailable: no cell-id database is connected"))
    }

    pub fn migration_pattern(_mobile: &str) -> Result<String> {
        Err(anyhow!("Migration analysis unavailable: no operator history is connected"))
    }
}
