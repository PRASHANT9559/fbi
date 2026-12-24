-- ============================================================================
-- 06_team_security.sql
-- TABLE 11 user_roles, TABLE 25 device_sessions, TABLE 26 export_audit.
-- ============================================================================

-- TABLE 11: user_roles (Role-Based Access Control)

-- ============================================================================



CREATE TABLE IF NOT EXISTS user_roles (

    user_id      TEXT PRIMARY KEY,

    role         TEXT NOT NULL DEFAULT 'Viewer'
                 CHECK (role IN ('Admin', 'Analyst', 'Viewer')), -- Admin, Analyst, Viewer

    -- Legacy JSON array kept for backward compatibility; authoritative RBAC is in 24_access_control.sql.
    permissions  TEXT,

    is_active    INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),

    mfa_enrolled INTEGER NOT NULL DEFAULT 0 CHECK (mfa_enrolled IN (0, 1)),

    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,

    updated_at   DATETIME DEFAULT CURRENT_TIMESTAMP

);

CREATE TRIGGER IF NOT EXISTS trg_user_roles_updated_at
AFTER UPDATE OF role, permissions, is_active, mfa_enrolled ON user_roles
BEGIN
    UPDATE user_roles
       SET updated_at = CURRENT_TIMESTAMP
     WHERE user_id = new.user_id;
END;

INSERT OR IGNORE INTO user_roles(user_id, role, is_active, mfa_enrolled)
VALUES ('system', 'Admin', 1, 0);



-- ============================================================================


-- TABLE 25: device_sessions (Agent login / device binding)

-- ============================================================================



CREATE TABLE IF NOT EXISTS device_sessions (

    session_id INTEGER PRIMARY KEY AUTOINCREMENT,

    agent_id   TEXT NOT NULL,

    device_id  TEXT,

    ip_address TEXT,

    login_at   DATETIME DEFAULT CURRENT_TIMESTAMP,

    expires_at DATETIME,

    revoked    INTEGER NOT NULL DEFAULT 0 CHECK (revoked IN (0, 1)),

    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,

    CHECK (expires_at IS NULL OR expires_at >= login_at)

);



CREATE INDEX IF NOT EXISTS idx_session_agent  ON device_sessions(agent_id);

CREATE INDEX IF NOT EXISTS idx_session_device ON device_sessions(device_id);



-- ============================================================================


-- TABLE 26: export_audit (Dossier / graph / case export accountability)

-- ============================================================================



CREATE TABLE IF NOT EXISTS export_audit (

    export_id         INTEGER PRIMARY KEY AUTOINCREMENT,

    agent_id          TEXT NOT NULL,

    export_type       TEXT CHECK (export_type IS NULL OR export_type IN ('dossier', 'graph_image', 'case_board', 'csv', 'pdf')),

    target_type       TEXT CHECK (target_type IS NULL OR target_type IN ('record', 'case', 'graph', 'batch')),

    target_id         TEXT,

    file_hash         TEXT,

    encryption_key_id TEXT,

    record_count      INTEGER NOT NULL DEFAULT 0 CHECK (record_count >= 0),

    exported_at       DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_export_agent ON export_audit(agent_id);

CREATE INDEX IF NOT EXISTS idx_export_at    ON export_audit(exported_at);

CREATE INDEX IF NOT EXISTS idx_export_hash  ON export_audit(file_hash);

-- Login audit & security incidents ------------------------------------------
-- Note: login_audit.agent_id intentionally avoids FK to user_roles so failed logins
-- targeting unknown agent IDs can still be audited.

CREATE TABLE IF NOT EXISTS login_audit (
    login_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id    TEXT NOT NULL,
    device_id   TEXT,
    ip_address  TEXT,
    auth_method TEXT NOT NULL DEFAULT 'pin' CHECK (auth_method IN ('pin', 'decoy_pin', 'biometric', 'steganography', 'token')),
    outcome     TEXT NOT NULL CHECK (outcome IN ('success', 'failed', 'locked', 'decoy')),
    detail      TEXT,
    occurred_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_login_agent   ON login_audit(agent_id);
CREATE INDEX IF NOT EXISTS idx_login_time    ON login_audit(occurred_at);
CREATE INDEX IF NOT EXISTS idx_login_outcome ON login_audit(outcome, occurred_at);

CREATE TABLE IF NOT EXISTS security_incidents (
    incident_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id      TEXT,
    incident_type TEXT NOT NULL,
    severity      TEXT NOT NULL DEFAULT 'high' CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    description   TEXT NOT NULL,
    status        TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'investigating', 'resolved', 'false_positive')),
    detected_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    resolved_at   DATETIME,
    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (resolved_at IS NULL OR resolved_at >= detected_at)
);

CREATE INDEX IF NOT EXISTS idx_sec_inc_status ON security_incidents(status);
CREATE INDEX IF NOT EXISTS idx_sec_inc_agent  ON security_incidents(agent_id);

-- ============================================================================
