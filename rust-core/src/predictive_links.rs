//! Predictive links — no constant probabilities and no invented GNN results.
//! A probability is only meaningful when computed from real node features.

use anyhow::{Result, anyhow};

pub struct PredictiveLinks;

impl PredictiveLinks {
    pub fn predict(_node_a: u64, _node_b: u64) -> Result<f32> {
        Err(anyhow!("Predictive link model unavailable: no model or features loaded"))
    }

    pub fn duplicate_probability(_id_a: u64, _id_b: u64) -> Result<f32> {
        Err(anyhow!("Duplicate scoring unavailable: no model or features loaded"))
    }

    pub fn predict_batch(_node_id: u64, _limit: usize) -> Result<String> {
        Err(anyhow!("Predictive link model unavailable"))
    }
}
