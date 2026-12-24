//! Graph Resolver — REAL multi-hop BFS and community detection.
//!
//! Every node and edge returned by this module comes from the SQLite shards
//! (`identity_links`, `family_relationships`). There are no synthetic nodes,
//! no invented communities and no hardcoded scores.

use crate::database::DatabaseManager;
use anyhow::{Result, anyhow};
use serde_json::json;
use std::collections::{HashMap, HashSet, VecDeque};

pub struct GraphResolver;

impl GraphResolver {
    /// Multi-hop BFS over real edges from the database.
    pub fn get_graph(db: &DatabaseManager, node_id: i64, max_hops: usize) -> Result<String> {
        // Normalise either a global id or a legacy shard-local uid before
        // walking edges, so graph nodes are always collision-free global ids.
        let seed_gid = db
            .canonical_gid(node_id)?
            .ok_or_else(|| anyhow!("Record {} does not exist", node_id))?;
        let seed = db
            .get_record_by_gid(seed_gid)?
            .ok_or_else(|| anyhow!("Record {} does not exist", node_id))?;

        let label = |uid: i64, rec: Option<&serde_json::Value>| -> String {
            rec.and_then(|r| r.get("full_name").and_then(|v| v.as_str()))
                .map(|s| s.to_string())
                .unwrap_or_else(|| format!("UID {}", uid))
        };

        let mut levels: HashMap<i64, usize> = HashMap::new();
        levels.insert(seed_gid, 0);
        let mut queue = VecDeque::new();
        queue.push_back(seed_gid);

        while let Some(current) = queue.pop_front() {
            let depth = *levels.get(&current).unwrap_or(&0);
            if depth >= max_hops {
                continue;
            }
            for (neighbor, relation) in db.neighbors(current)? {
                if !levels.contains_key(&neighbor) {
                    levels.insert(neighbor, depth + 1);
                    queue.push_back(neighbor);
                }
            }
        }

        let mut nodes: Vec<serde_json::Value> = Vec::new();
        let mut edges: Vec<serde_json::Value> = Vec::new();

        let mut uids: Vec<i64> = levels.keys().copied().collect();
        uids.sort_unstable();
        for uid in uids {
            let level = *levels.get(&uid).unwrap_or(&0);
            let rec = db.get_record(uid)?;
            nodes.push(json!({
                "id": uid,
                "label": label(uid, rec.as_ref()),
                "level": level
            }));
        }

        for &from in levels.keys() {
            for (to, relation) in db.neighbors(from)? {
                if levels.contains_key(&to) {
                    edges.push(json!({
                        "from": from,
                        "to": to,
                        "link_type": relation
                    }));
                }
            }
        }
        // De-duplicate undirected duplicates while keeping direction.
        edges.sort_by(|a, b| {
            let ka = format!("{}{}{}", a["from"], a["to"], a["link_type"]);
            let kb = format!("{}{}{}", b["from"], b["to"], b["link_type"]);
            ka.cmp(&kb)
        });
        edges.dedup();

        Ok(json!({
            "node_id": seed_gid,
            "seed_name": label(seed_gid, Some(&seed)),
            "max_hops": max_hops,
            "nodes": nodes,
            "edges": edges,
            "total_nodes": nodes.len(),
            "total_edges": edges.len(),
            "source": "sqlite_shards"
        })
        .to_string())
    }

    /// Connected components computed from real edges. The algorithm name is
    /// reported honestly — this is NOT Louvain modularity optimisation.
    pub fn detect_communities(db: &DatabaseManager) -> Result<String> {
        let edges = db.all_edges()?;
        let mut adjacency: HashMap<i64, HashSet<i64>> = HashMap::new();
        for (a, b, _) in &edges {
            adjacency.entry(*a).or_default().insert(*b);
            adjacency.entry(*b).or_default().insert(*a);
        }

        let mut seen: HashSet<i64> = HashSet::new();
        let mut communities: Vec<serde_json::Value> = Vec::new();
        let mut ids: Vec<i64> = adjacency.keys().copied().collect();
        ids.sort_unstable();

        for id in ids {
            if seen.contains(&id) {
                continue;
            }
            let mut component = Vec::new();
            let mut queue = VecDeque::new();
            queue.push_back(id);
            seen.insert(id);
            while let Some(current) = queue.pop_front() {
                component.push(current);
                if let Some(next) = adjacency.get(&current) {
                    for n in next {
                        if seen.insert(*n) {
                            queue.push_back(*n);
                        }
                    }
                }
            }
            component.sort_unstable();
            communities.push(json!({
                "id": communities.len() + 1,
                "name": format!("Connected component {}", communities.len() + 1),
                "members": component,
                "nodes": component.len()
            }));
        }

        Ok(json!({
            "algorithm": "connected-components",
            "source": "sqlite_shards",
            "total_communities": communities.len(),
            "communities": communities
        })
        .to_string())
    }

    /// Person-centric rings derived from real edges.
    pub fn get_ego_network(db: &DatabaseManager, node_id: i64, max_level: usize) -> Result<String> {
        let center = db
            .canonical_gid(node_id)?
            .ok_or_else(|| anyhow!("Record {} does not exist", node_id))?;
        let graph: serde_json::Value = serde_json::from_str(&Self::get_graph(db, center, max_level)?)?;
        let nodes = graph["nodes"].as_array().cloned().unwrap_or_default();
        let mut levels: Vec<serde_json::Value> = Vec::new();
        for level in 1..=max_level {
            let members: Vec<serde_json::Value> = nodes
                .iter()
                .filter(|n| n["level"].as_u64() == Some(level as u64))
                .cloned()
                .collect();
            levels.push(json!({
                "level": level,
                "nodes": members,
                "node_count": members.len()
            }));
        }
        let direct = levels.first()
            .and_then(|l| l["node_count"].as_u64())
            .unwrap_or(0);
        Ok(json!({
            "center_node": center,
            "max_level": max_level,
            "levels": levels,
            "stats": { "direct_contacts": direct },
            "source": "sqlite_shards"
        })
        .to_string())
    }

    /// Degree centrality over real edges. Threshold is applied to the real score.
    pub fn detect_kingpins(db: &DatabaseManager, threshold: f64) -> Result<String> {
        let edges = db.all_edges()?;
        let mut degree: HashMap<i64, usize> = HashMap::new();
        for (a, b, _) in &edges {
            *degree.entry(*a).or_insert(0) += 1;
            if a != b {
                *degree.entry(*b).or_insert(0) += 1;
            }
        }
        let mut ranked: Vec<(i64, usize)> = degree.into_iter().collect();
        ranked.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
        let nodes: Vec<serde_json::Value> = ranked
            .into_iter()
            .filter(|(_, d)| (*d as f64) >= threshold)
            .map(|(uid, degree)| json!({ "uid": uid, "degree": degree }))
            .collect();
        Ok(json!({
            "algorithm": "degree-centrality",
            "source": "sqlite_shards",
            "threshold": threshold,
            "nodes": nodes
        })
        .to_string())
    }

    /// Real BFS shortest path. Returns an empty path when unreachable.
    pub fn find_shortest_path(db: &DatabaseManager, source: i64, target: i64) -> Result<String> {
        let Some(source) = db.canonical_gid(source)? else {
            return Ok(json!({ "path": [], "hops": 0, "reachable": false }).to_string());
        };
        let Some(target) = db.canonical_gid(target)? else {
            return Ok(json!({ "path": [], "hops": 0, "reachable": false }).to_string());
        };
        let mut visited: HashSet<i64> = HashSet::new();
        let mut queue: VecDeque<(i64, Vec<i64>)> = VecDeque::new();
        visited.insert(source);
        queue.push_back((source, vec![source]));

        while let Some((current, path)) = queue.pop_front() {
            if current == target {
                return Ok(json!({
                    "path": path,
                    "hops": path.len() - 1,
                    "reachable": true
                })
                .to_string());
            }
            for (next, _) in db.neighbors(current)? {
                if visited.insert(next) {
                    let mut new_path = path.clone();
                    new_path.push(next);
                    queue.push_back((next, new_path));
                }
            }
        }
        Ok(json!({ "path": [], "hops": 0, "reachable": false }).to_string())
    }

    /// These modes have no real data source in this build. Report honestly.
    pub fn unsupported(feature: &str) -> Result<String> {
        Err(anyhow!(
            "{} is unavailable: no real data source is connected for this module",
            feature
        ))
    }
}
