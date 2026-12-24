-- ============================================================================
-- 25_data_quality.sql — P1 Data validation rules, runs, issues & reviews
-- ============================================================================

CREATE TABLE IF NOT EXISTS validation_rules (
    rule_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    rule_code       TEXT NOT NULL UNIQUE,
    table_name      TEXT NOT NULL DEFAULT 'indian_user_master',
    field_name      TEXT NOT NULL,
    rule_type       TEXT NOT NULL
                    CHECK (rule_type IN ('regex', 'range', 'referential', 'consistency', 'completeness')),
    pattern_or_expr TEXT NOT NULL,
    severity        TEXT NOT NULL DEFAULT 'medium'
                    CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    description     TEXT,
    active          INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO validation_rules(rule_code, table_name, field_name, rule_type, pattern_or_expr, severity, description) VALUES
    ('mobile_in_10', 'indian_user_master', 'primary_mobile', 'regex', '^(?:\+91[\s-]?|91[\s-]?|0)?[6-9]\d{9}$', 'high',   'Indian 10-digit mobile format'),
    ('pan_format',   'indian_user_master', 'pan_number',     'regex', '^[A-Za-z]{5}\d{4}[A-Za-z]$',             'high',   'PAN 10-char format'),
    ('pincode_in_6', 'indian_user_master', 'pincode',        'regex', '^[1-9]\d{5}$',                           'medium', '6-digit Indian PIN code'),
    ('ifsc_format',  'indian_user_master', 'ifsc_code',      'regex', '^[A-Za-z]{4}0[A-Za-z0-9]{6}$',           'medium', 'RBI 11-char IFSC format'),
    ('aadhaar_12',   'indian_user_master', 'aadhaar_id',     'regex', '^[1-9]\d{3}(?:[ -]?\d{4}){2}$',          'high',   '12-digit Aadhaar format'),
    ('gstin_15',     'indian_user_master', 'gstin_number',   'regex', '^\d{2}[A-Za-z]{5}\d{4}[A-Za-z][A-Za-z0-9]Z[A-Za-z0-9]$', 'medium', '15-char GSTIN format'),
    ('voter_epic',   'indian_user_master', 'voter_epic_no',  'regex', '^(?:[A-Za-z]{3}\d{7}|[A-Za-z0-9]{10})$', 'medium', 'Voter EPIC format'),
    ('dob_iso',      'indian_user_master', 'dob',            'regex', '^\d{4}-\d{2}-\d{2}$',                    'low',    'ISO YYYY-MM-DD birth date'),
    ('upi_format',   'indian_user_master', 'upi_handles',    'regex', '^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+$',       'medium', 'UPI VPA handle format');

CREATE TABLE IF NOT EXISTS validation_runs (
    run_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    scope         TEXT NOT NULL DEFAULT 'all_shards',
    total_checked INTEGER NOT NULL DEFAULT 0 CHECK (total_checked >= 0),
    issues_found  INTEGER NOT NULL DEFAULT 0 CHECK (issues_found >= 0),
    triggered_by  TEXT,
    status        TEXT NOT NULL DEFAULT 'running'
                  CHECK (status IN ('running', 'completed', 'failed')),
    started_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    finished_at   DATETIME,
    FOREIGN KEY(triggered_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (finished_at IS NULL OR finished_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_val_run_status ON validation_runs(status);
CREATE INDEX IF NOT EXISTS idx_val_run_by     ON validation_runs(triggered_by);

CREATE TABLE IF NOT EXISTS data_quality_issues (
    issue_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    run_id       INTEGER,
    user_uid     INTEGER NOT NULL,
    rule_id      INTEGER,
    table_name   TEXT NOT NULL DEFAULT 'indian_user_master',
    field_name   TEXT NOT NULL,
    severity     TEXT NOT NULL DEFAULT 'medium'
                 CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    issue_detail TEXT NOT NULL,
    status       TEXT NOT NULL DEFAULT 'open'
                 CHECK (status IN ('open', 'resolved', 'ignored')),
    resolved_by  TEXT,
    resolved_at  DATETIME,
    detected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(run_id)      REFERENCES validation_runs(run_id) ON DELETE SET NULL,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(rule_id)     REFERENCES validation_rules(rule_id) ON DELETE SET NULL,
    FOREIGN KEY(resolved_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_dq_run         ON data_quality_issues(run_id);
CREATE INDEX IF NOT EXISTS idx_dq_rule        ON data_quality_issues(rule_id);
CREATE INDEX IF NOT EXISTS idx_dq_uid         ON data_quality_issues(user_uid);
CREATE INDEX IF NOT EXISTS idx_dq_status      ON data_quality_issues(status);
CREATE INDEX IF NOT EXISTS idx_dq_severity    ON data_quality_issues(severity);
CREATE INDEX IF NOT EXISTS idx_dq_resolved_by ON data_quality_issues(resolved_by);

CREATE TABLE IF NOT EXISTS record_review_history (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid    INTEGER NOT NULL,
    reviewed_by TEXT NOT NULL,
    outcome     TEXT NOT NULL
                CHECK (outcome IN ('verified', 'flagged', 'corrected', 'rejected')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_rec_review_uid ON record_review_history(user_uid);
CREATE INDEX IF NOT EXISTS idx_rec_review_by  ON record_review_history(reviewed_by);

CREATE VIEW IF NOT EXISTS data_quality_summary_view AS
SELECT
    severity,
    status,
    COUNT(*) AS issue_count
FROM data_quality_issues
GROUP BY severity, status;
