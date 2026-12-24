-- ============================================================================
-- 03_identity.sql
-- TABLE 15 identity_links — duplicate / cross-shard identity resolution.
-- ============================================================================

-- TABLE 15: identity_links (Duplicate / Cross-Shard Identity Resolution)

-- ============================================================================



CREATE TABLE IF NOT EXISTS identity_links (

    link_id            INTEGER PRIMARY KEY AUTOINCREMENT,

    canonical_uid      INTEGER NOT NULL,

    canonical_shard_id INTEGER CHECK (canonical_shard_id IS NULL OR (canonical_shard_id > 0)),

    duplicate_uid      INTEGER NOT NULL,

    duplicate_shard_id INTEGER CHECK (duplicate_shard_id IS NULL OR (duplicate_shard_id > 0)),

    match_method       TEXT CHECK (match_method IS NULL OR match_method IN ('aadhaar', 'mobile', 'pan', 'fuzzy', 'email', 'other')),

    confidence         REAL CHECK (confidence IS NULL OR (confidence >= 0.0 AND confidence <= 1.0)),

    status             TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'rejected')),

    reviewed_by        TEXT,

    created_at         DATETIME DEFAULT CURRENT_TIMESTAMP,

    -- canonical_uid lives in this shard; duplicate_uid may reside in another shard.
    FOREIGN KEY(canonical_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(reviewed_by)   REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    UNIQUE(canonical_uid, duplicate_uid),

    CHECK (canonical_uid > 0 AND duplicate_uid > 0),

    CHECK (
        (canonical_shard_id IS NOT NULL AND duplicate_shard_id IS NOT NULL AND canonical_shard_id <> duplicate_shard_id)
        OR canonical_uid <> duplicate_uid
    )

);



CREATE INDEX IF NOT EXISTS idx_identity_dup         ON identity_links(duplicate_uid);

CREATE INDEX IF NOT EXISTS idx_identity_status      ON identity_links(status);

CREATE INDEX IF NOT EXISTS idx_identity_reviewed_by ON identity_links(reviewed_by);

CREATE UNIQUE INDEX IF NOT EXISTS uq_identity_same_shard_unordered
    ON identity_links(MIN(canonical_uid, duplicate_uid), MAX(canonical_uid, duplicate_uid))
    WHERE canonical_shard_id IS NULL AND duplicate_shard_id IS NULL;

-- Audit trail for identity match reviews & duplicate merges ------------------

CREATE TABLE IF NOT EXISTS identity_review_history (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    link_id     INTEGER NOT NULL,
    action      TEXT NOT NULL CHECK (action IN ('reviewed', 'confirmed', 'rejected', 'reopened')),
    reviewed_by TEXT NOT NULL,
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(link_id)     REFERENCES identity_links(link_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_identity_rev_link ON identity_review_history(link_id);
CREATE INDEX IF NOT EXISTS idx_identity_rev_by   ON identity_review_history(reviewed_by);

CREATE TABLE IF NOT EXISTS identity_merge_audit (
    merge_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    canonical_uid      INTEGER NOT NULL,
    canonical_shard_id INTEGER CHECK (canonical_shard_id IS NULL OR (canonical_shard_id > 0)),
    merged_uid         INTEGER NOT NULL,
    merged_shard_id    INTEGER CHECK (merged_shard_id IS NULL OR (merged_shard_id > 0)),
    merged_by          TEXT NOT NULL,
    merge_reason       TEXT,
    snapshot_json      TEXT,
    merged_at          DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(canonical_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(merged_by)     REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (canonical_uid > 0 AND merged_uid > 0),
    CHECK (
        (canonical_shard_id IS NOT NULL AND merged_shard_id IS NOT NULL AND canonical_shard_id <> merged_shard_id)
        OR canonical_uid <> merged_uid
    )
);

CREATE INDEX IF NOT EXISTS idx_identity_merge_canon ON identity_merge_audit(canonical_uid);
CREATE INDEX IF NOT EXISTS idx_identity_merge_dup   ON identity_merge_audit(merged_uid);
CREATE INDEX IF NOT EXISTS idx_identity_merge_by    ON identity_merge_audit(merged_by);

-- ============================================================================
