-- ============================================================================
-- 19_security_vault.sql — Tamper, vault timers, QR share, biometric keys
-- ============================================================================

CREATE TABLE IF NOT EXISTS tamper_events (
    event_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    incident_id  INTEGER,
    event_type   TEXT NOT NULL
                 CHECK (event_type IN ('screenshot', 'screen_record', 'root', 'debugger', 'usb', 'adb', 'frida', 'xposed', 'other')),
    detail       TEXT,
    severity     TEXT NOT NULL DEFAULT 'high'
                 CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    detected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    action_taken TEXT,
    device_id    TEXT,
    FOREIGN KEY(incident_id) REFERENCES security_incidents(incident_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_tamper_type     ON tamper_events(event_type);
CREATE INDEX IF NOT EXISTS idx_tamper_time     ON tamper_events(detected_at);
CREATE INDEX IF NOT EXISTS idx_tamper_incident ON tamper_events(incident_id);

CREATE TABLE IF NOT EXISTS vault_timers (
    timer_id                INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id                 TEXT NOT NULL,
    interval_days           INTEGER NOT NULL DEFAULT 30,
    armed_at                DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at              DATETIME,
    last_heartbeat_at       DATETIME,
    status                  TEXT NOT NULL DEFAULT 'armed' CHECK (status IN ('armed', 'warned', 'triggered', 'disarmed')),
    action                  TEXT NOT NULL DEFAULT 'wipe_local' CHECK (action IN ('wipe_local', 'lock_only', 'revoke_keys')),
    requires_confirmation   INTEGER NOT NULL DEFAULT 1 CHECK (requires_confirmation IN (0, 1)),
    confirmation_token_hash TEXT,
    recovery_policy         TEXT NOT NULL DEFAULT 'require_confirm'
                            CHECK (recovery_policy IN ('require_confirm', 'backup_first', 'admin_override')),
    grace_period_hours      INTEGER NOT NULL DEFAULT 24 CHECK (grace_period_hours >= 0),
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CHECK (interval_days > 0),
    CHECK (expires_at IS NULL OR expires_at >= armed_at)
);

CREATE INDEX IF NOT EXISTS idx_vault_user   ON vault_timers(user_id);
CREATE INDEX IF NOT EXISTS idx_vault_status ON vault_timers(status);
CREATE UNIQUE INDEX IF NOT EXISTS uq_vault_single_armed_per_user
    ON vault_timers(user_id) WHERE status = 'armed';

CREATE TABLE IF NOT EXISTS qr_share_audit (
    share_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id           TEXT NOT NULL,
    recipient_agent_id TEXT,
    target_type        TEXT NOT NULL CHECK (target_type IN ('record', 'case', 'graph')),
    target_id          TEXT NOT NULL,
    payload_hash       TEXT NOT NULL,
    created_at         DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at         DATETIME,
    revoked            INTEGER NOT NULL DEFAULT 0 CHECK (revoked IN (0, 1)),
    FOREIGN KEY(agent_id)           REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(recipient_agent_id) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (expires_at IS NULL OR expires_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_qr_agent     ON qr_share_audit(agent_id);
CREATE INDEX IF NOT EXISTS idx_qr_recipient ON qr_share_audit(recipient_agent_id);
CREATE INDEX IF NOT EXISTS idx_qr_target    ON qr_share_audit(target_type, target_id);

CREATE TABLE IF NOT EXISTS biometric_keys (
    key_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id        TEXT NOT NULL,
    key_alias      TEXT NOT NULL UNIQUE,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    invalidated_at DATETIME,
    status         TEXT NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active', 'invalidated', 'revoked')),
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_biometric_user ON biometric_keys(user_id);


CREATE TABLE IF NOT EXISTS key_rotation_history (
    rotation_id INTEGER PRIMARY KEY AUTOINCREMENT,
    key_alias   TEXT NOT NULL,
    rotated_by  TEXT NOT NULL,
    reason      TEXT,
    rotated_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(key_alias)  REFERENCES biometric_keys(key_alias) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY(rotated_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_key_rot_alias ON key_rotation_history(key_alias);
CREATE INDEX IF NOT EXISTS idx_key_rot_by    ON key_rotation_history(rotated_by);

CREATE TABLE IF NOT EXISTS security_incident_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    incident_id INTEGER NOT NULL,
    reviewed_by TEXT NOT NULL,
    verdict     TEXT NOT NULL CHECK (verdict IN ('confirmed', 'false_positive', 'mitigated')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(incident_id) REFERENCES security_incidents(incident_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_sec_rev_inc ON security_incident_reviews(incident_id);
CREATE INDEX IF NOT EXISTS idx_sec_rev_by  ON security_incident_reviews(reviewed_by);
