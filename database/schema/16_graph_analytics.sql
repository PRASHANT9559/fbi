-- ============================================================================
-- 16_graph_analytics.sql — Snapshots, communities, edge history, predictions
-- ============================================================================
-- Probabilities and community labels here are only stored when a real engine
-- produced them. Empty tables are valid; the UI must not invent results.
-- ============================================================================

CREATE TABLE IF NOT EXISTS graph_snapshots (
    snapshot_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    seed_uid      INTEGER NOT NULL CHECK (seed_uid > 0),
    seed_shard_id INTEGER CHECK (seed_shard_id IS NULL OR (seed_shard_id > 0)),
    max_hops      INTEGER NOT NULL DEFAULT 2 CHECK (max_hops >= 0),
    node_count    INTEGER NOT NULL DEFAULT 0 CHECK (node_count >= 0),
    edge_count    INTEGER NOT NULL DEFAULT 0 CHECK (edge_count >= 0),
    algorithm     TEXT NOT NULL DEFAULT 'bfs'
                  CHECK (algorithm IN ('bfs', 'connected_components', 'ego', 'shortest_path', 'other')),
    source        TEXT DEFAULT 'sqlite_shards',
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(seed_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_snapshot_seed ON graph_snapshots(seed_uid);
CREATE INDEX IF NOT EXISTS idx_snapshot_time ON graph_snapshots(created_at);

CREATE TABLE IF NOT EXISTS community_memberships (
    membership_id INTEGER PRIMARY KEY AUTOINCREMENT,
    snapshot_id   INTEGER,
    community_id  TEXT NOT NULL,
    user_uid      INTEGER NOT NULL CHECK (user_uid > 0),
    shard_id      INTEGER CHECK (shard_id IS NULL OR (shard_id > 0)),
    algorithm     TEXT,                          -- honest name, e.g. connected_components
    role          TEXT NOT NULL DEFAULT 'member'
                  CHECK (role IN ('member', 'bridge', 'isolated', 'hub')),
    confidence    REAL CHECK (confidence IS NULL OR (confidence >= 0.0 AND confidence <= 1.0)),
    source        TEXT,
    recorded_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(snapshot_id) REFERENCES graph_snapshots(snapshot_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_community_snapshot ON community_memberships(snapshot_id);
CREATE INDEX IF NOT EXISTS idx_community_group    ON community_memberships(community_id);
CREATE INDEX IF NOT EXISTS idx_community_user     ON community_memberships(user_uid);
CREATE UNIQUE INDEX IF NOT EXISTS uq_community_member
    ON community_memberships(snapshot_id, community_id, user_uid)
    WHERE snapshot_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS graph_edge_history (
    edge_history_id INTEGER PRIMARY KEY AUTOINCREMENT,
    from_uid        INTEGER NOT NULL CHECK (from_uid > 0),
    from_shard_id   INTEGER CHECK (from_shard_id IS NULL OR (from_shard_id > 0)),
    to_uid          INTEGER NOT NULL CHECK (to_uid > 0),
    to_shard_id     INTEGER CHECK (to_shard_id IS NULL OR (to_shard_id > 0)),
    link_type       TEXT,                        -- SHARED_PHONE | SAME_FATHER | SAME_ADDRESS ...
    relation_code   TEXT,
    valid_from      TEXT,
    valid_to        TEXT,
    status          TEXT NOT NULL DEFAULT 'active'
                    CHECK (status IN ('active', 'ended', 'disputed', 'historical')),
    source          TEXT,
    recorded_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    -- from_uid lives in this shard; to_uid may live in another shard.
    FOREIGN KEY(from_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    CHECK (
        (from_shard_id IS NOT NULL AND to_shard_id IS NOT NULL AND from_shard_id <> to_shard_id)
        OR from_uid <> to_uid
    ),
    CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_to >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_edge_from   ON graph_edge_history(from_uid);
CREATE INDEX IF NOT EXISTS idx_edge_to     ON graph_edge_history(to_uid);
CREATE INDEX IF NOT EXISTS idx_edge_status ON graph_edge_history(status);

CREATE TABLE IF NOT EXISTS predicted_links (
    prediction_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    source_uid      INTEGER NOT NULL CHECK (source_uid > 0),
    source_shard_id INTEGER CHECK (source_shard_id IS NULL OR (source_shard_id > 0)),
    target_uid      INTEGER NOT NULL CHECK (target_uid > 0),
    target_shard_id INTEGER CHECK (target_shard_id IS NULL OR (target_shard_id > 0)),
    probability     REAL NOT NULL,
    evidence_json   TEXT,
    status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'confirmed', 'rejected')),
    reviewed_by     TEXT,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    -- source_uid lives in this shard; target_uid may live in another shard.
    FOREIGN KEY(source_uid)  REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (probability >= 0 AND probability <= 1),
    CHECK (
        (source_shard_id IS NOT NULL AND target_shard_id IS NOT NULL AND source_shard_id <> target_shard_id)
        OR source_uid <> target_uid
    )
);

CREATE INDEX IF NOT EXISTS idx_prediction_source ON predicted_links(source_uid);
CREATE INDEX IF NOT EXISTS idx_prediction_target ON predicted_links(target_uid);
CREATE INDEX IF NOT EXISTS idx_prediction_status ON predicted_links(status);
CREATE INDEX IF NOT EXISTS idx_prediction_by     ON predicted_links(reviewed_by);
CREATE UNIQUE INDEX IF NOT EXISTS uq_predicted_link_pair
    ON predicted_links(source_uid, COALESCE(source_shard_id, 0), target_uid, COALESCE(target_shard_id, 0));

CREATE TABLE IF NOT EXISTS graph_review_history (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    snapshot_id INTEGER NOT NULL,
    reviewed_by TEXT NOT NULL,
    verdict     TEXT NOT NULL CHECK (verdict IN ('approved', 'flagged', 'superseded')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(snapshot_id) REFERENCES graph_snapshots(snapshot_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_graph_review_snap ON graph_review_history(snapshot_id);
CREATE INDEX IF NOT EXISTS idx_graph_review_by   ON graph_review_history(reviewed_by);

CREATE TABLE IF NOT EXISTS prediction_evaluations (
    eval_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    prediction_id    INTEGER NOT NULL,
    evaluated_by     TEXT NOT NULL,
    verdict          TEXT NOT NULL CHECK (verdict IN ('confirmed', 'rejected', 'inconclusive')),
    confidence_after REAL CHECK (confidence_after >= 0 AND confidence_after <= 1),
    evidence_note    TEXT,
    evaluated_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(prediction_id) REFERENCES predicted_links(prediction_id) ON DELETE CASCADE,
    FOREIGN KEY(evaluated_by)  REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_pred_eval_pred ON prediction_evaluations(prediction_id);
CREATE INDEX IF NOT EXISTS idx_pred_eval_by   ON prediction_evaluations(evaluated_by);
