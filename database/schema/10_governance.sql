-- ============================================================================
-- 10_governance.sql
-- TABLE 14 data_sources, TABLE 17 tags, TABLE 18 entity_tags, TABLE 22 consent_records, TABLE 23 schema_migrations, TABLE 24 sync_state.
-- ============================================================================

-- TABLE 14: data_sources (Source Registry — normalized data_sources column)

-- ============================================================================



CREATE TABLE IF NOT EXISTS data_sources (

    source_code  TEXT PRIMARY KEY,

    source_name  TEXT NOT NULL,

    source_type  TEXT CHECK (source_type IS NULL OR source_type IN ('telecom', 'gov', 'social', 'financial', 'manual', 'osint', 'other')),

    trust_score  REAL NOT NULL DEFAULT 0.5 CHECK (trust_score >= 0.0 AND trust_score <= 1.0),

    license_note TEXT,

    last_sync_at DATETIME

);



CREATE INDEX IF NOT EXISTS idx_datasource_type ON data_sources(source_type);



INSERT OR IGNORE INTO data_sources(source_code, source_name, source_type, trust_score) VALUES

    ('uidai',      'UIDAI / Aadhaar',        'gov',       0.99),

    ('pan',        'PAN / Income Tax',       'gov',       0.99),

    ('voter',      'Election Commission',    'gov',       0.95),

    ('epfo',       'EPFO / UAN',             'gov',       0.95),

    ('telecom',    'Telecom Operator Data',  'telecom',   0.80),

    ('truecaller', 'Truecaller',             'social',    0.60),

    ('manual',     'Manual Field Entry',     'manual',    0.70);



-- ============================================================================


-- TABLE 17: tags (Label taxonomy — watchlist se zyada flexible)

-- ============================================================================



CREATE TABLE IF NOT EXISTS tags (

    tag_id     INTEGER PRIMARY KEY AUTOINCREMENT,

    tag_code   TEXT NOT NULL UNIQUE,

    label      TEXT NOT NULL,

    color      TEXT DEFAULT '#42A5F5',

    category   TEXT NOT NULL DEFAULT 'custom'
               CHECK (category IN ('risk', 'status', 'custom', 'source')),

    created_by TEXT,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE

);

CREATE INDEX IF NOT EXISTS idx_tags_by ON tags(created_by);



INSERT OR IGNORE INTO tags(tag_code, label, color, category) VALUES

    ('suspect',   'Suspect',   '#FF1744', 'risk'),

    ('informant', 'Informant', '#00E676', 'status'),

    ('verified',  'Verified',  '#29B6F6', 'status'),

    ('priority',  'Priority',  '#FFB300', 'status'),

    ('custom',    'Custom',    '#42A5F5', 'custom');



-- ============================================================================


-- TABLE 18: entity_tags (Tags → person ya case)

-- ============================================================================



CREATE TABLE IF NOT EXISTS entity_tags (

    entity_tag_id INTEGER PRIMARY KEY AUTOINCREMENT,

    tag_id        INTEGER NOT NULL,

    user_uid      INTEGER,

    case_id       INTEGER,

    created_by    TEXT,

    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(tag_id)     REFERENCES tags(tag_id) ON DELETE CASCADE,

    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(case_id)    REFERENCES cases(case_id) ON DELETE CASCADE,

    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    CHECK (user_uid IS NOT NULL OR case_id IS NOT NULL)

);



CREATE INDEX IF NOT EXISTS idx_entity_tag_user ON entity_tags(user_uid);

CREATE INDEX IF NOT EXISTS idx_entity_tag_case ON entity_tags(case_id);

CREATE INDEX IF NOT EXISTS idx_entity_tag_by   ON entity_tags(created_by);

CREATE UNIQUE INDEX IF NOT EXISTS uq_entity_tag_user_only
    ON entity_tags(tag_id, user_uid) WHERE user_uid IS NOT NULL AND case_id IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_entity_tag_case_only
    ON entity_tags(tag_id, case_id) WHERE case_id IS NOT NULL AND user_uid IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_entity_tag_both
    ON entity_tags(tag_id, user_uid, case_id) WHERE user_uid IS NOT NULL AND case_id IS NOT NULL;



-- ============================================================================


-- TABLE 22: consent_records (DPDP Act / retention / deletion requests)

-- ============================================================================



CREATE TABLE IF NOT EXISTS consent_records (

    consent_id         INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid           INTEGER NOT NULL,

    purpose_code       TEXT,

    lawful_basis       TEXT,

    consent_given      INTEGER NOT NULL DEFAULT 0 CHECK (consent_given IN (0, 1)),

    consent_at         DATETIME,

    withdrawn_at       DATETIME,

    retention_days     INTEGER CHECK (retention_days IS NULL OR retention_days > 0),

    deletion_requested INTEGER NOT NULL DEFAULT 0 CHECK (deletion_requested IN (0, 1)),

    created_at         DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(purpose_code) REFERENCES processing_purposes(purpose_code) ON DELETE SET NULL ON UPDATE CASCADE,

    CHECK (withdrawn_at IS NULL OR consent_at IS NULL OR withdrawn_at >= consent_at)

);



CREATE INDEX IF NOT EXISTS idx_consent_uid      ON consent_records(user_uid);

CREATE INDEX IF NOT EXISTS idx_consent_deletion ON consent_records(deletion_requested);

CREATE INDEX IF NOT EXISTS idx_consent_purpose  ON consent_records(purpose_code);



-- ============================================================================


-- TABLE 23: schema_migrations (Schema version per shard)

-- ============================================================================



CREATE TABLE IF NOT EXISTS schema_migrations (

    version     INTEGER PRIMARY KEY,

    description TEXT,

    checksum    TEXT,

    applied_at  DATETIME DEFAULT CURRENT_TIMESTAMP

);



INSERT OR IGNORE INTO schema_migrations(version, description, checksum) VALUES

    (1, 'Core master + FTS + audit tables', 'sha256:core_v1'),

    (2, 'relation_types + family_relationships', 'sha256:rel_v2'),

    (3, 'Data quality, governance and workflow tables', 'sha256:gov_v3'),

    (4, 'Privacy, evidence chain, RBAC, data quality, import, backup & online cache', 'sha256:ext_v4');

CREATE TABLE IF NOT EXISTS schema_migration_history (
    history_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    migration_version INTEGER NOT NULL,
    action            TEXT NOT NULL CHECK (action IN ('applied', 'verified', 'rolled_back', 'failed')),
    checksum_verified INTEGER NOT NULL DEFAULT 0 CHECK (checksum_verified IN (0, 1)),
    actor             TEXT,
    notes             TEXT,
    recorded_at       DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(migration_version) REFERENCES schema_migrations(version) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_schema_mig_hist_ver ON schema_migration_history(migration_version);



-- ============================================================================


-- TABLE 24: sync_state (per-shard sync health; dynamic shard count)

-- ============================================================================



CREATE TABLE IF NOT EXISTS sync_state (

    shard_id      INTEGER PRIMARY KEY CHECK (shard_id > 0), -- any positive shard number

    shard_name    TEXT,

    last_sync_at  DATETIME,

    pending_edits INTEGER NOT NULL DEFAULT 0 CHECK (pending_edits >= 0),

    status        TEXT NOT NULL DEFAULT 'idle'
                  CHECK (status IN ('idle', 'syncing', 'error', 'offline')),

    last_error    TEXT,

    updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP

);

CREATE TRIGGER IF NOT EXISTS trg_sync_state_updated_at
AFTER UPDATE OF shard_name, last_sync_at, pending_edits, status, last_error ON sync_state
BEGIN
    UPDATE sync_state
       SET updated_at = CURRENT_TIMESTAMP
     WHERE shard_id = new.shard_id;
END;



-- sync_state rows are populated by the engine from discovered shard files
-- (part_*.db), so no fixed 1..24 seed is inserted here.



CREATE INDEX IF NOT EXISTS idx_sync_status ON sync_state(status);



-- ============================================================================
