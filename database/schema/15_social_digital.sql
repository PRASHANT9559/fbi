-- ============================================================================
-- 15_social_digital.sql — Social accounts, digital footprint, breaches
-- ============================================================================
-- Complements `aliases` (04) and the social columns in indian_user_master.
-- ============================================================================

CREATE TABLE IF NOT EXISTS social_accounts (
    account_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER,
    platform      TEXT NOT NULL,                 -- instagram | twitter_x | telegram | facebook | linkedin | github
    handle        TEXT NOT NULL,
    profile_url   TEXT,
    display_name  TEXT,
    followers     INTEGER NOT NULL DEFAULT 0 CHECK (followers >= 0),
    verified      INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
    first_seen    DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen     DATETIME,
    data_source   TEXT,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    UNIQUE(platform, handle)
);

CREATE INDEX IF NOT EXISTS idx_social_user     ON social_accounts(user_uid);
CREATE INDEX IF NOT EXISTS idx_social_handle   ON social_accounts(handle);
CREATE INDEX IF NOT EXISTS idx_social_platform ON social_accounts(platform);

CREATE TABLE IF NOT EXISTS social_posts (
    post_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    account_id    INTEGER NOT NULL,
    posted_at     DATETIME,
    text_content  TEXT,
    post_url      TEXT,
    location_text TEXT,
    engagement    INTEGER NOT NULL DEFAULT 0 CHECK (engagement >= 0),
    source        TEXT,
    captured_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(account_id) REFERENCES social_accounts(account_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_post_account ON social_posts(account_id);
CREATE INDEX IF NOT EXISTS idx_post_time    ON social_posts(posted_at);

CREATE TABLE IF NOT EXISTS email_breaches (
    breach_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid       INTEGER,
    email          TEXT NOT NULL,
    breach_name    TEXT NOT NULL,
    breach_year    INTEGER CHECK (breach_year IS NULL OR (breach_year >= 1990 AND breach_year <= 2100)),
    exposed_fields TEXT,                         -- JSON array of exposed field names
    source         TEXT,
    discovered_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    UNIQUE(email, breach_name)
);

CREATE INDEX IF NOT EXISTS idx_breach_email ON email_breaches(email);
CREATE INDEX IF NOT EXISTS idx_breach_year  ON email_breaches(breach_year);
CREATE INDEX IF NOT EXISTS idx_breach_uid   ON email_breaches(user_uid);

CREATE TABLE IF NOT EXISTS device_fingerprints (
    fingerprint_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid       INTEGER,
    device_id_hash TEXT NOT NULL,                -- hashed, never a raw unique ID
    platform       TEXT,
    os_version     TEXT,
    app_version    TEXT,
    ip_address     TEXT,
    first_seen     DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen      DATETIME,
    data_source    TEXT,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    CHECK (last_seen IS NULL OR first_seen IS NULL OR last_seen >= first_seen)
);

CREATE INDEX IF NOT EXISTS idx_fingerprint_user ON device_fingerprints(user_uid);
CREATE INDEX IF NOT EXISTS idx_fingerprint_hash ON device_fingerprints(device_id_hash);
CREATE UNIQUE INDEX IF NOT EXISTS uq_fingerprint_user
    ON device_fingerprints(device_id_hash, user_uid) WHERE user_uid IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_fingerprint_unassigned
    ON device_fingerprints(device_id_hash) WHERE user_uid IS NULL;

CREATE TABLE IF NOT EXISTS darkweb_mentions (
    mention_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid        INTEGER,
    identifier      TEXT NOT NULL,                -- email, mobile, name, handle
    identifier_type TEXT,
    source_dump     TEXT,
    found_at        DATETIME,
    context_text    TEXT,
    severity        TEXT NOT NULL DEFAULT 'medium'
                    CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    source          TEXT,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_darkweb_identifier ON darkweb_mentions(identifier);
CREATE INDEX IF NOT EXISTS idx_darkweb_severity   ON darkweb_mentions(severity);
CREATE INDEX IF NOT EXISTS idx_darkweb_uid        ON darkweb_mentions(user_uid);

CREATE TABLE IF NOT EXISTS username_links (
    link_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    handle     TEXT NOT NULL,
    platform_a TEXT NOT NULL,
    platform_b TEXT NOT NULL,
    user_uid   INTEGER,
    confidence REAL CHECK (confidence IS NULL OR (confidence >= 0.0 AND confidence <= 1.0)),
    evidence   TEXT,
    source     TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    CHECK (platform_a <> platform_b),
    UNIQUE(handle, platform_a, platform_b)
);

CREATE INDEX IF NOT EXISTS idx_username_handle ON username_links(handle);
CREATE INDEX IF NOT EXISTS idx_username_user   ON username_links(user_uid);

-- ============================================================================
-- Review recommendation: digital-source verification and an explicit expiry
-- queue for sensitive breach/dark-web data. No automatic data generation.
-- ============================================================================

CREATE TABLE IF NOT EXISTS source_verification_history (
    verification_id INTEGER PRIMARY KEY AUTOINCREMENT,
    resource_type   TEXT NOT NULL
                    CHECK (resource_type IN ('social_account', 'social_post', 'email_breach',
                                             'device_fingerprint', 'darkweb_mention', 'username_link')),
    resource_id     INTEGER,
    method          TEXT NOT NULL
                    CHECK (method IN ('manual', 'provider_api', 'cross_source', 'document')),
    outcome         TEXT NOT NULL
                    CHECK (outcome IN ('verified', 'rejected', 'uncertain')),
    verified_by     TEXT NOT NULL,
    notes           TEXT,
    verified_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(verified_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_source_verif_resource ON source_verification_history(resource_type, resource_id);
CREATE INDEX IF NOT EXISTS idx_source_verif_outcome  ON source_verification_history(outcome);
CREATE INDEX IF NOT EXISTS idx_source_verif_by       ON source_verification_history(verified_by);

CREATE TABLE IF NOT EXISTS data_expiry_queue (
    expiry_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_id     INTEGER,
    resource_type TEXT NOT NULL,
    resource_id   INTEGER,
    expires_at    DATETIME,
    action        TEXT NOT NULL DEFAULT 'review'
                  CHECK (action IN ('review', 'anonymize', 'delete', 'archive')),
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'processed', 'deferred', 'cancelled')),
    processed_at  DATETIME,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(policy_id) REFERENCES retention_policies(policy_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_expiry_queue_due    ON data_expiry_queue(expires_at);
CREATE INDEX IF NOT EXISTS idx_expiry_queue_status ON data_expiry_queue(status);
CREATE INDEX IF NOT EXISTS idx_expiry_queue_policy ON data_expiry_queue(policy_id);
