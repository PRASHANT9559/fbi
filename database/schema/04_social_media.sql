-- ============================================================================
-- 04_social_media.sql
-- TABLE 16 aliases — name variants and transliterations used by social/digital footprint matching.
-- ============================================================================

-- TABLE 16: aliases (Naam ke variant / transliteration)

-- ============================================================================



CREATE TABLE IF NOT EXISTS aliases (

    alias_id    INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid    INTEGER NOT NULL,

    alias_name  TEXT NOT NULL,

    alias_type  TEXT NOT NULL DEFAULT 'nickname'
                CHECK (alias_type IN ('nickname', 'transliteration', 'spelling', 'maiden', 'old_name', 'other')),

    script      TEXT CHECK (script IS NULL OR script IN ('Devanagari', 'Latin', 'other')),

    confidence  REAL CHECK (confidence IS NULL OR (confidence >= 0.0 AND confidence <= 1.0)),

    source_code TEXT,                    -- data_sources.source_code

    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,

    UNIQUE(user_uid, alias_name COLLATE NOCASE)

);



CREATE INDEX IF NOT EXISTS idx_alias_name   ON aliases(alias_name COLLATE NOCASE);

CREATE INDEX IF NOT EXISTS idx_alias_uid    ON aliases(user_uid);

CREATE INDEX IF NOT EXISTS idx_alias_source ON aliases(source_code);



-- ============================================================================

-- Social / digital footprint view over the flattened master columns.
CREATE VIEW IF NOT EXISTS social_media_profile AS
SELECT
    user_uid,
    full_name,
    instagram_id,
    facebook_url,
    twitter_x_handle,
    linkedin_url,
    telegram_username,
    telegram_user_id,
    device_model,
    device_os,
    last_known_ip,
    data_sources,
    updated_at
FROM indian_user_master;

CREATE VIEW IF NOT EXISTS social_media_profile_restricted AS
SELECT
    user_uid,
    full_name,
    instagram_id,
    twitter_x_handle,
    telegram_username,
    device_os,
    CASE
        WHEN last_known_ip IS NOT NULL AND instr(last_known_ip, '.') > 0 THEN 'MASKED_IP'
        ELSE ''
    END AS ip_status,
    data_sources,
    updated_at
FROM indian_user_master;

-- ============================================================================
-- Alias verification history — who confirmed/rejected an alias and on what
-- basis. The alias itself remains unchanged.
-- ============================================================================

CREATE TABLE IF NOT EXISTS alias_verification_history (
    verification_id INTEGER PRIMARY KEY AUTOINCREMENT,
    alias_id        INTEGER NOT NULL,
    method          TEXT NOT NULL
                    CHECK (method IN ('manual', 'document', 'social_profile', 'cross_source')),
    result          TEXT NOT NULL
                    CHECK (result IN ('confirmed', 'rejected', 'uncertain')),
    verified_by     TEXT NOT NULL,
    evidence_ref    TEXT,
    notes           TEXT,
    verified_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(alias_id)    REFERENCES aliases(alias_id) ON DELETE CASCADE,
    FOREIGN KEY(verified_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_alias_verif_alias  ON alias_verification_history(alias_id);
CREATE INDEX IF NOT EXISTS idx_alias_verif_result ON alias_verification_history(result);
CREATE INDEX IF NOT EXISTS idx_alias_verif_by     ON alias_verification_history(verified_by);
