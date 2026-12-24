-- ============================================================================
-- 21_reports.sql — Generated reports and dashboard cache
-- ============================================================================

CREATE TABLE IF NOT EXISTS intel_reports (
    report_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    title        TEXT NOT NULL,
    report_type  TEXT NOT NULL DEFAULT 'dossier'
                 CHECK (report_type IN ('dossier', 'case', 'graph', 'comparison', 'summary', 'other')),
    generated_by TEXT,
    target_type  TEXT CHECK (target_type IS NULL OR target_type IN ('record', 'case', 'graph', 'batch')),
    target_id    TEXT,
    content_json TEXT CHECK (content_json IS NULL OR json_valid(content_json)),
    file_hash    TEXT,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(generated_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_report_type         ON intel_reports(report_type);
CREATE INDEX IF NOT EXISTS idx_report_target       ON intel_reports(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_report_time         ON intel_reports(created_at);
CREATE INDEX IF NOT EXISTS idx_report_generated_by ON intel_reports(generated_by);

CREATE TABLE IF NOT EXISTS dashboard_cache (
    cache_key    TEXT PRIMARY KEY,
    payload_json TEXT NOT NULL CHECK (json_valid(payload_json)),
    source       TEXT,
    computed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at   DATETIME
);

CREATE INDEX IF NOT EXISTS idx_dashboard_time   ON dashboard_cache(computed_at);
CREATE INDEX IF NOT EXISTS idx_dashboard_expiry ON dashboard_cache(expires_at);

-- ============================================================================
-- Review recommendation: a report is immutable per version, each access is
-- audited, and dashboard layout is an explicit per-user preference.
-- ============================================================================

CREATE TABLE IF NOT EXISTS report_versions (
    version_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    report_id      INTEGER NOT NULL,
    version_no     INTEGER NOT NULL CHECK (version_no > 0),
    content_hash   TEXT NOT NULL,
    content_json   TEXT CHECK (content_json IS NULL OR json_valid(content_json)),
    change_summary TEXT,
    created_by     TEXT,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(report_id)  REFERENCES intel_reports(report_id) ON DELETE RESTRICT,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE(report_id, version_no)
);

CREATE INDEX IF NOT EXISTS idx_report_version_report ON report_versions(report_id);
CREATE INDEX IF NOT EXISTS idx_report_version_by     ON report_versions(created_by);

CREATE TRIGGER IF NOT EXISTS trg_report_versions_no_update
BEFORE UPDATE ON report_versions
BEGIN
    SELECT RAISE(ABORT, 'report_versions entries are immutable');
END;

CREATE TRIGGER IF NOT EXISTS trg_report_versions_no_delete
BEFORE DELETE ON report_versions
BEGIN
    SELECT RAISE(ABORT, 'report_versions entries are immutable');
END;

CREATE TABLE IF NOT EXISTS report_access_audit (
    access_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    report_id   INTEGER NOT NULL,
    actor_id    TEXT NOT NULL,
    action      TEXT NOT NULL
                CHECK (action IN ('view', 'download', 'share', 'delete')),
    decision    TEXT NOT NULL CHECK (decision IN ('allow', 'deny')),
    reason      TEXT,
    accessed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(report_id) REFERENCES intel_reports(report_id) ON DELETE RESTRICT,
    FOREIGN KEY(actor_id)  REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_report_access_report ON report_access_audit(report_id);
CREATE INDEX IF NOT EXISTS idx_report_access_actor  ON report_access_audit(actor_id);

CREATE TRIGGER IF NOT EXISTS trg_report_access_no_update
BEFORE UPDATE ON report_access_audit
BEGIN
    SELECT RAISE(ABORT, 'report_access_audit is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_report_access_no_delete
BEFORE DELETE ON report_access_audit
BEGIN
    SELECT RAISE(ABORT, 'report_access_audit is immutable and append-only');
END;

CREATE TABLE IF NOT EXISTS dashboard_preferences (
    preference_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id         TEXT NOT NULL UNIQUE,
    dashboard_code  TEXT NOT NULL DEFAULT 'default',
    layout_json     TEXT CHECK (layout_json IS NULL OR json_valid(layout_json)),
    refresh_seconds INTEGER NOT NULL DEFAULT 300 CHECK (refresh_seconds > 0),
    theme           TEXT NOT NULL DEFAULT 'tactical',
    updated_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TRIGGER IF NOT EXISTS trg_dashboard_prefs_updated_at
AFTER UPDATE OF user_id, dashboard_code, layout_json, refresh_seconds, theme ON dashboard_preferences
BEGIN
    UPDATE dashboard_preferences
       SET updated_at = CURRENT_TIMESTAMP
     WHERE preference_id = new.preference_id;
END;
