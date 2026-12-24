-- ============================================================================
-- 22_privacy_compliance.sql — P0 Privacy, retention & DPDP consent lifecycle
-- ============================================================================

CREATE TABLE IF NOT EXISTS retention_policies (
    policy_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_code    TEXT NOT NULL UNIQUE,
    data_category  TEXT NOT NULL
                   CHECK (data_category IN ('master_record', 'cdr', 'financial', 'geo', 'online_cache', 'comms', 'social', 'body', 'audit', 'other')),
    retention_days INTEGER NOT NULL CHECK (retention_days > 0),
    auto_action    TEXT NOT NULL DEFAULT 'review'
                   CHECK (auto_action IN ('archive', 'anonymize', 'delete', 'review')),
    legal_basis    TEXT,
    is_active      INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_retention_category ON retention_policies(data_category);

INSERT OR IGNORE INTO retention_policies(policy_code, data_category, retention_days, auto_action, legal_basis) VALUES
    ('online_cache_default', 'online_cache', 30,  'delete',    'Operational freshness'),
    ('geo_pins_standard',    'geo',          365, 'review',    'Lawful investigation retention'),
    ('master_standard',      'master_record',1825,'review',    'Statutory case archive');

CREATE TABLE IF NOT EXISTS deletion_requests (
    deletion_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER NOT NULL,
    requested_by  TEXT NOT NULL,
    reason        TEXT,
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'approved', 'in_progress', 'completed', 'rejected')),
    verified_by   TEXT,
    verified_at   DATETIME,
    executed_at   DATETIME,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(requested_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(verified_by)  REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (verified_at IS NULL OR verified_at >= created_at),
    CHECK (executed_at IS NULL OR verified_at IS NULL OR executed_at >= verified_at)
);

CREATE INDEX IF NOT EXISTS idx_deletion_uid    ON deletion_requests(user_uid);
CREATE INDEX IF NOT EXISTS idx_deletion_status ON deletion_requests(status);
CREATE INDEX IF NOT EXISTS idx_deletion_req_by ON deletion_requests(requested_by);
CREATE INDEX IF NOT EXISTS idx_deletion_ver_by ON deletion_requests(verified_by);

CREATE TABLE IF NOT EXISTS data_access_requests (
    request_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER,
    request_type  TEXT NOT NULL
                  CHECK (request_type IN ('export', 'rectification', 'erasure', 'restriction', 'access')),
    requester_ref TEXT NOT NULL,
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'verified', 'fulfilled', 'rejected')),
    fulfilled_by  TEXT,
    fulfilled_at  DATETIME,
    notes         TEXT,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(fulfilled_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (fulfilled_at IS NULL OR fulfilled_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_dar_uid    ON data_access_requests(user_uid);
CREATE INDEX IF NOT EXISTS idx_dar_status ON data_access_requests(status);
CREATE INDEX IF NOT EXISTS idx_dar_by     ON data_access_requests(fulfilled_by);

CREATE TABLE IF NOT EXISTS processing_purposes (
    purpose_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    purpose_code  TEXT NOT NULL UNIQUE,
    title         TEXT NOT NULL,
    lawful_basis  TEXT NOT NULL,
    description   TEXT,
    active        INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO processing_purposes(purpose_code, title, lawful_basis, description) VALUES
    ('lawful_inquiry', 'Authorized Investigation', 'statutory_duty', 'Case-linked identity & entity correlation'),
    ('data_quality',   'Record Deduplication',     'legitimate_interest', 'Maintaining accuracy across shards');

CREATE TABLE IF NOT EXISTS consent_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    consent_id  INTEGER NOT NULL,
    user_uid    INTEGER NOT NULL,
    action      TEXT NOT NULL
                CHECK (action IN ('granted', 'withdrawn', 'renewed', 'expired', 'deletion_requested')),
    actor       TEXT,
    reason      TEXT,
    recorded_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(consent_id) REFERENCES consent_records(consent_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(actor)      REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_consent_hist_uid   ON consent_history(user_uid);
CREATE INDEX IF NOT EXISTS idx_consent_hist_cid   ON consent_history(consent_id);
CREATE INDEX IF NOT EXISTS idx_consent_hist_actor ON consent_history(actor);
