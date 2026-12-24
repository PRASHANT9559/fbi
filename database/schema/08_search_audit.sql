-- ============================================================================
-- 08_search_audit.sql
-- TABLE 7 audit_log, TABLE 8 search_history, TABLE 9 saved_searches, TABLE 10 activity_log.
-- ============================================================================

-- TABLE 7: audit_log (Version History / Change Tracking)

-- ============================================================================



CREATE TABLE IF NOT EXISTS audit_log (

    audit_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid INTEGER NOT NULL,

    field_name TEXT NOT NULL,

    old_value TEXT,

    new_value TEXT,

    changed_by TEXT,

    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    change_reason TEXT,

    prev_hash TEXT,

    entry_hash TEXT,

    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE RESTRICT,

    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_audit_uid        ON audit_log(user_uid);

CREATE INDEX IF NOT EXISTS idx_audit_changed_at ON audit_log(changed_at);

CREATE INDEX IF NOT EXISTS idx_audit_changed_by ON audit_log(changed_by);

CREATE TRIGGER IF NOT EXISTS trg_audit_log_no_update
BEFORE UPDATE ON audit_log
BEGIN
    SELECT RAISE(ABORT, 'audit_log is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_log_no_delete
BEFORE DELETE ON audit_log
BEGIN
    SELECT RAISE(ABORT, 'audit_log is immutable and append-only');
END;



-- ============================================================================


-- TABLE 8: search_history (User Search Tracking)

-- ============================================================================



CREATE TABLE IF NOT EXISTS search_history (

    search_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_id TEXT NOT NULL,                     -- Agent who searched

    query_text TEXT NOT NULL,

    query_type TEXT CHECK (query_type IS NULL OR query_type IN ('normal', 'batch', 'reverse', 'fuzzy', 'cross-field', 'ocr', 'other')),

    results_count INTEGER NOT NULL DEFAULT 0 CHECK (results_count >= 0),

    search_time_ms INTEGER NOT NULL DEFAULT 0 CHECK (search_time_ms >= 0),

    is_redacted INTEGER NOT NULL DEFAULT 0 CHECK (is_redacted IN (0, 1)),

    expires_at DATETIME,

    searched_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_search_user ON search_history(user_id);

CREATE INDEX IF NOT EXISTS idx_search_searched_at ON search_history(searched_at);

CREATE INDEX IF NOT EXISTS idx_search_expires_at ON search_history(expires_at);



-- ============================================================================


-- TABLE 9: saved_searches (Bookmarked / Saved Search Queries)

-- ============================================================================



CREATE TABLE IF NOT EXISTS saved_searches (

    saved_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_id TEXT NOT NULL,

    search_name TEXT NOT NULL,

    query_text TEXT NOT NULL,

    filters TEXT,                              -- JSON filters

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,

    UNIQUE(user_id, search_name)

);



CREATE INDEX IF NOT EXISTS idx_saved_user ON saved_searches(user_id);



-- ============================================================================


-- TABLE 10: activity_log (Agent Activity / Accountability)

-- ============================================================================



CREATE TABLE IF NOT EXISTS activity_log (

    activity_id INTEGER PRIMARY KEY AUTOINCREMENT,

    agent_id TEXT NOT NULL,

    action TEXT NOT NULL
           CHECK (action IN ('searched', 'pinned', 'edited', 'viewed', 'exported', 'deleted', 'login', 'other')),

    target_type TEXT CHECK (target_type IS NULL OR target_type IN ('record', 'graph', 'case', 'dossier', 'alert', 'system')),

    target_id TEXT,

    details TEXT,

    ip_address TEXT,

    device_id TEXT,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_activity_agent ON activity_log(agent_id);

CREATE INDEX IF NOT EXISTS idx_activity_created ON activity_log(created_at);

-- Bookmarks / Favorites (feature #6) -----------------------------------------

CREATE TABLE IF NOT EXISTS bookmarks (
    bookmark_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id     TEXT NOT NULL,
    target_type TEXT NOT NULL CHECK (target_type IN ('record', 'case', 'graph', 'search')),
    target_id   TEXT NOT NULL,
    label       TEXT,
    notes       TEXT,
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    UNIQUE(user_id, target_type, target_id)
);

CREATE INDEX IF NOT EXISTS idx_bookmark_user   ON bookmarks(user_id);
CREATE INDEX IF NOT EXISTS idx_bookmark_target ON bookmarks(target_type, target_id);

-- ============================================================================

-- Review recommendation: archive old audit entries instead of deleting them,
-- and group agent actions into explicit sessions for accountability.
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS audit_log_archive (
    archive_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    original_audit_id INTEGER,
    user_uid          INTEGER,
    field_name        TEXT,
    old_value         TEXT,
    new_value         TEXT,
    changed_by        TEXT,
    changed_at        DATETIME,
    archive_reason    TEXT,
    archived_at       DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_audit_archive_uid  ON audit_log_archive(user_uid);
CREATE INDEX IF NOT EXISTS idx_audit_archive_time ON audit_log_archive(archived_at);

CREATE TRIGGER IF NOT EXISTS trg_audit_archive_no_update
BEFORE UPDATE ON audit_log_archive
BEGIN
    SELECT RAISE(ABORT, 'audit_log_archive is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_archive_no_delete
BEFORE DELETE ON audit_log_archive
BEGIN
    SELECT RAISE(ABORT, 'audit_log_archive is immutable and append-only');
END;

CREATE TABLE IF NOT EXISTS user_activity_sessions (
    session_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id      TEXT NOT NULL,
    started_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    ended_at      DATETIME,
    ip_address    TEXT,
    device_id     TEXT,
    actions_count INTEGER NOT NULL DEFAULT 0 CHECK (actions_count >= 0),
    status        TEXT NOT NULL DEFAULT 'active'
                  CHECK (status IN ('active', 'closed', 'expired', 'terminated')),
    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CHECK (ended_at IS NULL OR ended_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_activity_session_agent  ON user_activity_sessions(agent_id);
CREATE INDEX IF NOT EXISTS idx_activity_session_status ON user_activity_sessions(status);
