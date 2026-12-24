-- ============================================================================
-- 09_alerts.sql
-- TABLE 3 watchlist, TABLE 21 alerts — tripwire / geofence / anomaly events.
-- ============================================================================

-- TABLE 3: watchlist (Tripwire / Silent Alert)

-- ============================================================================



CREATE TABLE IF NOT EXISTS watchlist (

    watchlist_id INTEGER PRIMARY KEY AUTOINCREMENT,

    identifier TEXT NOT NULL,                  -- mobile, name, pan, aadhaar, etc.

    identifier_type TEXT NOT NULL
                    CHECK (identifier_type IN ('mobile', 'name', 'pan', 'aadhaar', 'address', 'email', 'vehicle', 'imei', 'upi', 'other')),

    tag TEXT,                                  -- "Suspect Alpha", "Watchlist", etc.

    added_by TEXT,

    added_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    active INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),

    FOREIGN KEY(added_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    UNIQUE(identifier, identifier_type)

);



CREATE INDEX IF NOT EXISTS idx_watchlist_identifier ON watchlist(identifier);

CREATE INDEX IF NOT EXISTS idx_watchlist_type       ON watchlist(identifier_type);

CREATE INDEX IF NOT EXISTS idx_watchlist_active     ON watchlist(identifier) WHERE active = 1;

CREATE INDEX IF NOT EXISTS idx_watchlist_added_by   ON watchlist(added_by);



-- Alert rules (declared before alerts so alerts.rule_id can reference them) ---

CREATE TABLE IF NOT EXISTS alert_rules (
    rule_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    rule_code      TEXT NOT NULL UNIQUE,
    rule_name      TEXT NOT NULL,
    alert_type     TEXT NOT NULL
                   CHECK (alert_type IN ('watchlist_hit', 'geofence', 'proximity', 'anomaly', 'sim_swap', 'tamper', 'other')),
    severity       TEXT NOT NULL DEFAULT 'medium' CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    condition_json TEXT,
    is_enabled     INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
    created_by     TEXT,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_alert_rules_by ON alert_rules(created_by);



-- ============================================================================


-- TABLE 21: alerts (Tripwire / Geofence / Anomaly events)

-- ============================================================================



CREATE TABLE IF NOT EXISTS alerts (

    alert_id      INTEGER PRIMARY KEY AUTOINCREMENT,

    watchlist_id  INTEGER,

    rule_id       INTEGER,

    user_uid      INTEGER,

    identifier    TEXT,

    alert_type    TEXT NOT NULL
                  CHECK (alert_type IN ('watchlist_hit', 'geofence', 'proximity', 'anomaly', 'sim_swap', 'tamper', 'other')),

    severity      TEXT NOT NULL DEFAULT 'medium'
                  CHECK (severity IN ('low', 'medium', 'high', 'critical')),

    message       TEXT,

    is_read       INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),

    action_taken  TEXT,

    triggered_at  DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(watchlist_id) REFERENCES watchlist(watchlist_id) ON DELETE SET NULL,

    FOREIGN KEY(rule_id)      REFERENCES alert_rules(rule_id) ON DELETE SET NULL,

    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_alert_watch    ON alerts(watchlist_id);

CREATE INDEX IF NOT EXISTS idx_alert_rule     ON alerts(rule_id);

CREATE INDEX IF NOT EXISTS idx_alert_uid      ON alerts(user_uid);

CREATE INDEX IF NOT EXISTS idx_alert_unread   ON alerts(is_read);

CREATE INDEX IF NOT EXISTS idx_alert_severity ON alerts(severity);

-- Alert acknowledgements & history -------------------------------------------

CREATE TABLE IF NOT EXISTS alert_acknowledgements (
    ack_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    alert_id    INTEGER NOT NULL,
    acked_by    TEXT NOT NULL,
    notes       TEXT,
    acked_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(alert_id) REFERENCES alerts(alert_id) ON DELETE CASCADE,
    FOREIGN KEY(acked_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE(alert_id, acked_by)
);

CREATE INDEX IF NOT EXISTS idx_alert_ack_alert ON alert_acknowledgements(alert_id);
CREATE INDEX IF NOT EXISTS idx_alert_ack_by    ON alert_acknowledgements(acked_by);

CREATE TABLE IF NOT EXISTS alert_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    alert_id    INTEGER NOT NULL,
    old_state   TEXT CHECK (old_state IS NULL OR old_state IN ('new', 'read', 'acknowledged', 'investigating', 'resolved', 'dismissed')),
    new_state   TEXT NOT NULL CHECK (new_state IN ('new', 'read', 'acknowledged', 'investigating', 'resolved', 'dismissed')),
    changed_by  TEXT,
    changed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(alert_id)   REFERENCES alerts(alert_id) ON DELETE CASCADE,
    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_alert_hist_alert ON alert_history(alert_id);
CREATE INDEX IF NOT EXISTS idx_alert_hist_by    ON alert_history(changed_by);

-- ============================================================================
