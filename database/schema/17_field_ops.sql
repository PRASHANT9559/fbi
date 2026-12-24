-- ============================================================================
-- 17_field_ops.sql — Geofences, GPS pins, proximity events, field reports
-- ============================================================================

CREATE TABLE IF NOT EXISTS geofences (
    geofence_id INTEGER PRIMARY KEY AUTOINCREMENT,
    name        TEXT NOT NULL,
    center_lat  REAL NOT NULL CHECK (center_lat >= -90.0 AND center_lat <= 90.0),
    center_lng  REAL NOT NULL CHECK (center_lng >= -180.0 AND center_lng <= 180.0),
    radius_m    INTEGER NOT NULL DEFAULT 1000,
    created_by  TEXT,
    active      INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (radius_m > 0)
);

CREATE INDEX IF NOT EXISTS idx_geofence_active ON geofences(active);
CREATE INDEX IF NOT EXISTS idx_geofence_by     ON geofences(created_by);

CREATE TABLE IF NOT EXISTS geofence_hits (
    hit_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    geofence_id INTEGER NOT NULL,
    user_uid    INTEGER,
    latitude    REAL CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),
    longitude   REAL CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0)),
    distance_m  REAL CHECK (distance_m IS NULL OR distance_m >= 0),
    detected_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    severity    TEXT NOT NULL DEFAULT 'medium'
                CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    source      TEXT,
    FOREIGN KEY(geofence_id) REFERENCES geofences(geofence_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_geohit_fence  ON geofence_hits(geofence_id);
CREATE INDEX IF NOT EXISTS idx_geohit_user   ON geofence_hits(user_uid);
CREATE INDEX IF NOT EXISTS idx_geohit_coords ON geofence_hits(latitude, longitude);

CREATE TABLE IF NOT EXISTS gps_pins (
    pin_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid    INTEGER,
    case_id     INTEGER,
    latitude    REAL NOT NULL CHECK (latitude >= -90.0 AND latitude <= 90.0),
    longitude   REAL NOT NULL CHECK (longitude >= -180.0 AND longitude <= 180.0),
    label       TEXT,
    accuracy_m  REAL CHECK (accuracy_m IS NULL OR accuracy_m >= 0),
    pinned_by   TEXT,
    pinned_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    source      TEXT,
    FOREIGN KEY(user_uid)  REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(case_id)   REFERENCES cases(case_id) ON DELETE SET NULL,
    FOREIGN KEY(pinned_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (user_uid IS NOT NULL OR case_id IS NOT NULL OR (label IS NOT NULL AND TRIM(label) <> ''))
);

CREATE INDEX IF NOT EXISTS idx_pin_user   ON gps_pins(user_uid);
CREATE INDEX IF NOT EXISTS idx_pin_case   ON gps_pins(case_id);
CREATE INDEX IF NOT EXISTS idx_pin_coords ON gps_pins(latitude, longitude);
CREATE INDEX IF NOT EXISTS idx_pin_by     ON gps_pins(pinned_by);

CREATE TABLE IF NOT EXISTS proximity_events (
    proximity_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_a         INTEGER NOT NULL CHECK (user_a > 0),
    shard_a        INTEGER CHECK (shard_a IS NULL OR (shard_a > 0)),
    user_b         INTEGER NOT NULL CHECK (user_b > 0),
    shard_b        INTEGER CHECK (shard_b IS NULL OR (shard_b > 0)),
    shared_pincode TEXT,
    distance_m     REAL CHECK (distance_m IS NULL OR distance_m >= 0),
    meeting_type   TEXT CHECK (meeting_type IS NULL OR meeting_type IN ('shared_address', 'shared_pincode', 'shared_contact', 'gps_overlap', 'other')),
    detected_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    severity       TEXT NOT NULL DEFAULT 'medium'
                   CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    source         TEXT,
    -- user_a lives in this shard; user_b may live in another shard.
    FOREIGN KEY(user_a) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    CHECK (
        (shard_a IS NOT NULL AND shard_b IS NOT NULL AND shard_a <> shard_b)
        OR user_a <> user_b
    )
);

CREATE INDEX IF NOT EXISTS idx_proximity_a ON proximity_events(user_a);
CREATE INDEX IF NOT EXISTS idx_proximity_b ON proximity_events(user_b);

CREATE TABLE IF NOT EXISTS field_reports (
    report_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id       INTEGER,
    agent_id      TEXT NOT NULL,
    title         TEXT NOT NULL,
    template_code TEXT DEFAULT 'generic',
    body          TEXT,
    location_text TEXT,
    media_refs    TEXT,                           -- JSON array of encrypted attachment paths
    status        TEXT NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'submitted', 'reviewed', 'archived')),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(case_id)  REFERENCES cases(case_id) ON DELETE SET NULL,
    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_field_report_case  ON field_reports(case_id);
CREATE INDEX IF NOT EXISTS idx_field_report_agent ON field_reports(agent_id);

CREATE TRIGGER IF NOT EXISTS trg_field_reports_updated_at
AFTER UPDATE OF case_id, agent_id, title, template_code, body, location_text, media_refs, status ON field_reports
BEGIN
    UPDATE field_reports
       SET updated_at = CURRENT_TIMESTAMP
     WHERE report_id = new.report_id;
END;

-- ============================================================================
-- Review recommendation: field reports need a review decision, and location
-- evidence needs its own retention lifecycle under documented authority.
-- ============================================================================

CREATE TABLE IF NOT EXISTS field_report_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    report_id   INTEGER NOT NULL,
    reviewer_id TEXT NOT NULL,
    decision    TEXT NOT NULL
                CHECK (decision IN ('approved', 'changes_requested', 'rejected', 'escalated')),
    comments    TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(report_id)   REFERENCES field_reports(report_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewer_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_field_report_review_report ON field_report_reviews(report_id);
CREATE INDEX IF NOT EXISTS idx_field_report_review_result ON field_report_reviews(decision);
CREATE INDEX IF NOT EXISTS idx_field_report_review_by     ON field_report_reviews(reviewer_id);

CREATE TABLE IF NOT EXISTS location_data_retention (
    retention_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_id     INTEGER,
    resource_type TEXT NOT NULL
                  CHECK (resource_type IN ('geofence_hit', 'gps_pin', 'proximity_event')),
    resource_id   INTEGER,
    user_uid      INTEGER,
    expires_at    DATETIME,
    action        TEXT NOT NULL DEFAULT 'review'
                  CHECK (action IN ('review', 'anonymize', 'delete')),
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'processed', 'deferred', 'cancelled')),
    processed_at  DATETIME,
    FOREIGN KEY(policy_id) REFERENCES retention_policies(policy_id) ON DELETE SET NULL,
    FOREIGN KEY(user_uid)  REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_location_retention_user   ON location_data_retention(user_uid);
CREATE INDEX IF NOT EXISTS idx_location_retention_expiry ON location_data_retention(expires_at);
CREATE INDEX IF NOT EXISTS idx_location_retention_policy ON location_data_retention(policy_id);
