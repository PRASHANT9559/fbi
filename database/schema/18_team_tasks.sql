-- ============================================================================
-- 18_team_tasks.sql — Case tasks, P2P sync state
-- ============================================================================

CREATE TABLE IF NOT EXISTS case_tasks (
    task_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id      INTEGER NOT NULL,
    title        TEXT NOT NULL,
    description  TEXT,
    assignee_id  TEXT,
    assigned_by  TEXT,
    status       TEXT NOT NULL DEFAULT 'open'
                 CHECK (status IN ('open', 'in_progress', 'done', 'blocked')),
    priority     TEXT NOT NULL DEFAULT 'medium'
                 CHECK (priority IN ('low', 'medium', 'high', 'critical')),
    due_at       DATETIME,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    completed_at DATETIME,
    FOREIGN KEY(case_id)     REFERENCES cases(case_id) ON DELETE CASCADE,
    FOREIGN KEY(assignee_id) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(assigned_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (completed_at IS NULL OR completed_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_task_case        ON case_tasks(case_id);
CREATE INDEX IF NOT EXISTS idx_task_assignee    ON case_tasks(assignee_id);
CREATE INDEX IF NOT EXISTS idx_task_assigned_by ON case_tasks(assigned_by);
CREATE INDEX IF NOT EXISTS idx_task_status      ON case_tasks(status);

CREATE TRIGGER IF NOT EXISTS trg_case_tasks_updated_at
AFTER UPDATE OF case_id, title, description, assignee_id, assigned_by, status, priority, due_at, completed_at ON case_tasks
BEGIN
    UPDATE case_tasks
       SET updated_at = CURRENT_TIMESTAMP
     WHERE task_id = new.task_id;
END;

CREATE TABLE IF NOT EXISTS p2p_sync_state (
    sync_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    peer_id       TEXT NOT NULL,
    device_id     TEXT,
    dataset       TEXT NOT NULL
                  CHECK (dataset IN ('cases', 'watchlist', 'search_logs', 'local_edits', 'all')),
    direction     TEXT NOT NULL DEFAULT 'both'
                  CHECK (direction IN ('push', 'pull', 'both')),
    last_sync_at  DATETIME,
    pending_edits INTEGER NOT NULL DEFAULT 0 CHECK (pending_edits >= 0),
    status        TEXT NOT NULL DEFAULT 'idle'
                  CHECK (status IN ('idle', 'syncing', 'error', 'offline')),
    last_error    TEXT,
    updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(peer_id, dataset)
);

CREATE INDEX IF NOT EXISTS idx_p2p_peer   ON p2p_sync_state(peer_id);
CREATE INDEX IF NOT EXISTS idx_p2p_status ON p2p_sync_state(status);

CREATE TRIGGER IF NOT EXISTS trg_p2p_sync_updated_at
AFTER UPDATE OF peer_id, device_id, dataset, direction, last_sync_at, pending_edits, status, last_error ON p2p_sync_state
BEGIN
    UPDATE p2p_sync_state
       SET updated_at = CURRENT_TIMESTAMP
     WHERE sync_id = new.sync_id;
END;

CREATE TABLE IF NOT EXISTS task_comments (
    comment_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    task_id     INTEGER NOT NULL,
    author_id   TEXT NOT NULL,
    body        TEXT NOT NULL,
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(task_id)   REFERENCES case_tasks(task_id) ON DELETE CASCADE,
    FOREIGN KEY(author_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_task_comment_task   ON task_comments(task_id);
CREATE INDEX IF NOT EXISTS idx_task_comment_author ON task_comments(author_id);

CREATE TABLE IF NOT EXISTS task_status_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    task_id     INTEGER NOT NULL,
    old_status  TEXT CHECK (old_status IS NULL OR old_status IN ('open', 'in_progress', 'done', 'blocked')),
    new_status  TEXT NOT NULL CHECK (new_status IN ('open', 'in_progress', 'done', 'blocked')),
    changed_by  TEXT NOT NULL,
    changed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(task_id)    REFERENCES case_tasks(task_id) ON DELETE CASCADE,
    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_task_hist_task ON task_status_history(task_id);
CREATE INDEX IF NOT EXISTS idx_task_hist_by   ON task_status_history(changed_by);

CREATE TABLE IF NOT EXISTS sync_conflicts (
    conflict_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    dataset             TEXT NOT NULL,
    record_key          TEXT NOT NULL,
    local_peer          TEXT,
    remote_peer         TEXT,
    local_hash          TEXT,
    remote_hash         TEXT,
    local_payload_json  TEXT,
    remote_payload_json TEXT,
    resolution          TEXT NOT NULL DEFAULT 'pending'
                        CHECK (resolution IN ('pending', 'keep_local', 'accept_remote', 'merged', 'ignored')),
    resolved_by         TEXT,
    detected_at         DATETIME DEFAULT CURRENT_TIMESTAMP,
    resolved_at         DATETIME,
    FOREIGN KEY(resolved_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE(dataset, record_key, local_peer, remote_peer)
);

CREATE INDEX IF NOT EXISTS idx_sync_conf_res ON sync_conflicts(resolution);
CREATE INDEX IF NOT EXISTS idx_sync_conf_by  ON sync_conflicts(resolved_by);
