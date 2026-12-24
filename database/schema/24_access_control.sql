-- ============================================================================
-- 24_access_control.sql — P0 Normalized RBAC, policies & permission audit
--
-- REFERENCE SCHEMA ONLY: the Flutter client does not enforce these tables at
-- runtime. They are exposed through manual schema-extension CRUD, access to
-- local data is gated only by the app lock (single-operator model), and the
-- natively exported `fbi_check_user_role` returns unavailable. Do not represent
-- this schema as an authorization boundary.
-- ============================================================================

CREATE TABLE IF NOT EXISTS role_permissions (
    perm_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    role_name     TEXT NOT NULL CHECK (role_name IN ('Admin', 'Analyst', 'Viewer')),
    resource_name TEXT NOT NULL,
    action_name   TEXT NOT NULL CHECK (action_name IN ('read', 'write', 'export', 'delete', 'admin')),
    allowed       INTEGER NOT NULL DEFAULT 1 CHECK (allowed IN (0, 1)),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(role_name, resource_name, action_name)
);

CREATE INDEX IF NOT EXISTS idx_role_perm_role ON role_permissions(role_name);

INSERT OR IGNORE INTO role_permissions(role_name, resource_name, action_name, allowed) VALUES
    ('Admin',   'master_records',    'read',   1),
    ('Admin',   'master_records',    'write',  1),
    ('Admin',   'master_records',    'export', 1),
    ('Admin',   'master_records',    'delete', 1),
    ('Admin',   'vault_timers',      'admin',  1),
    ('Admin',   'evidence_chain',    'read',   1),
    ('Admin',   'evidence_chain',    'write',  1),
    ('Admin',   'privacy_compliance','admin',  1),
    ('Admin',   'backup_history',    'admin',  1),
    ('Analyst', 'master_records',    'read',   1),
    ('Analyst', 'master_records',    'write',  1),
    ('Analyst', 'master_records',    'export', 1),
    ('Analyst', 'cases',             'write',  1),
    ('Analyst', 'evidence_chain',    'read',   1),
    ('Analyst', 'evidence_chain',    'write',  1),
    ('Analyst', 'cdr_records',       'read',   1),
    ('Analyst', 'financial',         'read',   1),
    ('Analyst', 'body_profiles',     'read',   1),
    ('Viewer',  'master_records',    'read',   1),
    ('Viewer',  'cases',             'read',   1);

CREATE TABLE IF NOT EXISTS user_permission_overrides (
    override_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id       TEXT NOT NULL,
    resource_name TEXT NOT NULL,
    action_name   TEXT NOT NULL CHECK (action_name IN ('read', 'write', 'export', 'delete', 'admin')),
    allowed       INTEGER NOT NULL CHECK (allowed IN (0, 1)),
    granted_by    TEXT NOT NULL,
    reason        TEXT,
    expires_at    DATETIME,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id)    REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY(granted_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE(user_id, resource_name, action_name)
);

CREATE INDEX IF NOT EXISTS idx_user_override_uid ON user_permission_overrides(user_id);
CREATE INDEX IF NOT EXISTS idx_user_override_exp ON user_permission_overrides(expires_at);
CREATE INDEX IF NOT EXISTS idx_user_override_by  ON user_permission_overrides(granted_by);

CREATE TABLE IF NOT EXISTS access_policies (
    policy_id                INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_code              TEXT NOT NULL UNIQUE,
    resource_name            TEXT NOT NULL,
    min_role                 TEXT NOT NULL CHECK (min_role IN ('Admin', 'Analyst', 'Viewer')),
    requires_mfa             INTEGER NOT NULL DEFAULT 0 CHECK (requires_mfa IN (0, 1)),
    requires_case_assignment INTEGER NOT NULL DEFAULT 0 CHECK (requires_case_assignment IN (0, 1)),
    description              TEXT,
    active                   INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at               DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO access_policies(policy_code, resource_name, min_role, requires_mfa, requires_case_assignment, description) VALUES
    ('pii_full_dossier', 'master_profile_360',       'Analyst', 1, 0, 'Full unmasked dossier access'),
    ('pii_restricted',   'master_profile_restricted','Viewer',  0, 0, 'Minimum-field masked profile view'),
    ('vault_wipe_ctrl',  'vault_timers',             'Admin',   1, 0, 'Confirm or disarm wipe timers');

CREATE TABLE IF NOT EXISTS permission_audit (
    audit_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id       TEXT NOT NULL,
    resource_name TEXT NOT NULL,
    action_name   TEXT NOT NULL,
    decision      TEXT NOT NULL CHECK (decision IN ('allow', 'deny')),
    reason        TEXT,
    evaluated_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_perm_audit_uid  ON permission_audit(user_id);
CREATE INDEX IF NOT EXISTS idx_perm_audit_res  ON permission_audit(resource_name, action_name);
CREATE INDEX IF NOT EXISTS idx_perm_audit_time ON permission_audit(evaluated_at);

CREATE TRIGGER IF NOT EXISTS trg_perm_audit_no_update
BEFORE UPDATE ON permission_audit
BEGIN
    SELECT RAISE(ABORT, 'permission_audit is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_perm_audit_no_delete
BEFORE DELETE ON permission_audit
BEGIN
    SELECT RAISE(ABORT, 'permission_audit is immutable and append-only');
END;
