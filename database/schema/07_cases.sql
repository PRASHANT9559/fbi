-- ============================================================================
-- 07_cases.sql
-- TABLE 2 local_edits, TABLE 4-6 case board, TABLE 19 attachments, TABLE 20 case_assignments, TABLE 27 notes.
-- ============================================================================

-- TABLE 2: local_edits (Delta Sync Layer — Phone Internal Storage)

-- ============================================================================



CREATE TABLE IF NOT EXISTS local_edits (

    edit_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid INTEGER NOT NULL,

    field_name TEXT NOT NULL,

    old_value TEXT,

    new_value TEXT,

    edited_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    edited_by TEXT,

    synced_to_shard INTEGER NOT NULL DEFAULT 0 CHECK (synced_to_shard IN (0, 1)),

    FOREIGN KEY(user_uid)  REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(edited_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_local_edits_uid    ON local_edits(user_uid);

CREATE INDEX IF NOT EXISTS idx_local_edits_synced ON local_edits(synced_to_shard);

CREATE INDEX IF NOT EXISTS idx_local_edits_by     ON local_edits(edited_by);



-- ============================================================================


-- TABLE 4: cases (Investigation Case Boards)

-- ============================================================================



CREATE TABLE IF NOT EXISTS cases (

    case_id     INTEGER PRIMARY KEY AUTOINCREMENT,

    case_name   TEXT NOT NULL,

    description TEXT,

    status      TEXT NOT NULL DEFAULT 'open'
                CHECK (status IN ('open', 'active', 'on_hold', 'review', 'closed', 'archived')),

    priority    TEXT NOT NULL DEFAULT 'medium'
                CHECK (priority IN ('low', 'medium', 'high', 'critical')),

    created_by  TEXT,

    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,

    updated_at  DATETIME DEFAULT CURRENT_TIMESTAMP,

    active      INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),

    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_cases_active     ON cases(active);

CREATE INDEX IF NOT EXISTS idx_cases_status     ON cases(status);

CREATE INDEX IF NOT EXISTS idx_cases_created_by ON cases(created_by);

CREATE TRIGGER IF NOT EXISTS trg_cases_updated_at
AFTER UPDATE OF case_name, description, status, priority, created_by, active ON cases
BEGIN
    UPDATE cases
       SET updated_at = CURRENT_TIMESTAMP
     WHERE case_id = new.case_id;
END;



-- ============================================================================


-- TABLE 5: case_nodes (Pinned nodes on Case Board)

-- ============================================================================



CREATE TABLE IF NOT EXISTS case_nodes (

    case_node_id INTEGER PRIMARY KEY AUTOINCREMENT,

    case_id INTEGER NOT NULL,

    user_uid INTEGER NOT NULL,

    node_label TEXT,

    node_color TEXT DEFAULT '#42A5F5',

    position_x REAL DEFAULT 0,

    position_y REAL DEFAULT 0,

    pinned_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    pinned_by TEXT,

    FOREIGN KEY(case_id)   REFERENCES cases(case_id) ON DELETE CASCADE,

    FOREIGN KEY(user_uid)  REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(pinned_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    UNIQUE(case_id, user_uid)

);



CREATE INDEX IF NOT EXISTS idx_case_nodes_case ON case_nodes(case_id);

CREATE INDEX IF NOT EXISTS idx_case_nodes_uid  ON case_nodes(user_uid);

CREATE INDEX IF NOT EXISTS idx_case_nodes_by   ON case_nodes(pinned_by);



-- ============================================================================


-- TABLE 6: case_links (Custom arrows between nodes on Case Board)

-- ============================================================================



CREATE TABLE IF NOT EXISTS case_links (

    case_link_id INTEGER PRIMARY KEY AUTOINCREMENT,

    case_id INTEGER NOT NULL,

    source_node_id INTEGER NOT NULL,

    target_node_id INTEGER NOT NULL,

    link_label TEXT,

    link_type TEXT NOT NULL DEFAULT 'custom'
              CHECK (link_type IN ('custom', 'hypothesis', 'confirmed', 'family', 'financial', 'comms')),

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(case_id)        REFERENCES cases(case_id) ON DELETE CASCADE,

    FOREIGN KEY(source_node_id) REFERENCES case_nodes(case_node_id) ON DELETE CASCADE,

    FOREIGN KEY(target_node_id) REFERENCES case_nodes(case_node_id) ON DELETE CASCADE,

    CHECK (source_node_id <> target_node_id)

);



CREATE INDEX IF NOT EXISTS idx_case_links_case ON case_links(case_id);

CREATE INDEX IF NOT EXISTS idx_case_links_src  ON case_links(source_node_id);

CREATE INDEX IF NOT EXISTS idx_case_links_dst  ON case_links(target_node_id);

CREATE TRIGGER IF NOT EXISTS trg_case_links_same_case_ins
BEFORE INSERT ON case_links
BEGIN
    SELECT CASE
        WHEN (SELECT case_id FROM case_nodes WHERE case_node_id = new.source_node_id) <> new.case_id
          OR (SELECT case_id FROM case_nodes WHERE case_node_id = new.target_node_id) <> new.case_id
        THEN RAISE(ABORT, 'case_links nodes must belong to the same case_id')
    END;
END;

CREATE TRIGGER IF NOT EXISTS trg_case_links_same_case_upd
BEFORE UPDATE OF case_id, source_node_id, target_node_id ON case_links
BEGIN
    SELECT CASE
        WHEN (SELECT case_id FROM case_nodes WHERE case_node_id = new.source_node_id) <> new.case_id
          OR (SELECT case_id FROM case_nodes WHERE case_node_id = new.target_node_id) <> new.case_id
        THEN RAISE(ABORT, 'case_links nodes must belong to the same case_id')
    END;
END;



-- ============================================================================


-- TABLE 19: attachments (Case / Record evidence files)

-- ============================================================================



CREATE TABLE IF NOT EXISTS attachments (

    attachment_id     INTEGER PRIMARY KEY AUTOINCREMENT,

    case_id           INTEGER,

    user_uid          INTEGER,

    file_name         TEXT NOT NULL,

    file_type         TEXT CHECK (file_type IS NULL OR file_type IN ('pdf', 'image', 'audio', 'doc', 'video', 'other')),

    mime_type         TEXT,

    size_bytes        INTEGER CHECK (size_bytes IS NULL OR size_bytes >= 0),

    sha256_hash       TEXT,

    encrypted_path    TEXT NOT NULL,

    encryption_key_id TEXT,

    uploaded_by       TEXT,

    created_at        DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(case_id)     REFERENCES cases(case_id) ON DELETE CASCADE,

    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(uploaded_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    CHECK (case_id IS NOT NULL OR user_uid IS NOT NULL)

);



CREATE INDEX IF NOT EXISTS idx_attach_case ON attachments(case_id);

CREATE INDEX IF NOT EXISTS idx_attach_uid  ON attachments(user_uid);

CREATE INDEX IF NOT EXISTS idx_attach_hash ON attachments(sha256_hash);

CREATE INDEX IF NOT EXISTS idx_attach_by   ON attachments(uploaded_by);



-- ============================================================================


-- TABLE 20: case_assignments (Case → Agent assignment)

-- ============================================================================



CREATE TABLE IF NOT EXISTS case_assignments (

    assignment_id INTEGER PRIMARY KEY AUTOINCREMENT,

    case_id       INTEGER NOT NULL,

    agent_id      TEXT NOT NULL,             -- user_roles.user_id

    role_in_case  TEXT NOT NULL DEFAULT 'member'
                  CHECK (role_in_case IN ('lead', 'member', 'reviewer')),

    assigned_by   TEXT,

    assigned_at   DATETIME DEFAULT CURRENT_TIMESTAMP,

    status        TEXT NOT NULL DEFAULT 'active'
                  CHECK (status IN ('active', 'completed', 'revoked')),

    FOREIGN KEY(case_id)     REFERENCES cases(case_id) ON DELETE CASCADE,

    FOREIGN KEY(agent_id)    REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,

    FOREIGN KEY(assigned_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    UNIQUE(case_id, agent_id)

);



CREATE INDEX IF NOT EXISTS idx_assign_case  ON case_assignments(case_id);

CREATE INDEX IF NOT EXISTS idx_assign_agent ON case_assignments(agent_id);

CREATE INDEX IF NOT EXISTS idx_assign_by    ON case_assignments(assigned_by);



-- ============================================================================


-- TABLE 27: notes (Free-form agent notes on person / case)

-- ============================================================================



CREATE TABLE IF NOT EXISTS notes (

    note_id    INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid   INTEGER,

    case_id    INTEGER,

    author     TEXT NOT NULL,

    note_text  TEXT NOT NULL,

    pinned     INTEGER NOT NULL DEFAULT 0 CHECK (pinned IN (0, 1)),

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(case_id)  REFERENCES cases(case_id) ON DELETE CASCADE,

    CHECK (user_uid IS NOT NULL OR case_id IS NOT NULL)

);



CREATE INDEX IF NOT EXISTS idx_notes_uid  ON notes(user_uid);

CREATE INDEX IF NOT EXISTS idx_notes_case ON notes(case_id);

CREATE TRIGGER IF NOT EXISTS trg_notes_updated_at
AFTER UPDATE OF user_uid, case_id, author, note_text, pinned ON notes
BEGIN
    UPDATE notes
       SET updated_at = CURRENT_TIMESTAMP
     WHERE note_id = new.note_id;
END;

-- Case lifecycle history & formal reviews -----------------------------------

CREATE TABLE IF NOT EXISTS case_status_history (
    status_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id     INTEGER NOT NULL,
    old_status  TEXT,
    new_status  TEXT NOT NULL CHECK (new_status IN ('open', 'active', 'on_hold', 'review', 'closed', 'archived')),
    changed_by  TEXT NOT NULL,
    reason      TEXT,
    changed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(case_id)    REFERENCES cases(case_id) ON DELETE CASCADE,
    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_case_status_hist ON case_status_history(case_id);
CREATE INDEX IF NOT EXISTS idx_case_status_by   ON case_status_history(changed_by);

CREATE TABLE IF NOT EXISTS case_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id     INTEGER NOT NULL,
    reviewer_id TEXT NOT NULL,
    decision    TEXT NOT NULL CHECK (decision IN ('approved', 'changes_requested', 'escalated', 'closed')),
    comments    TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(case_id)     REFERENCES cases(case_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewer_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_case_reviews_case     ON case_reviews(case_id);
CREATE INDEX IF NOT EXISTS idx_case_reviews_reviewer ON case_reviews(reviewer_id);

-- ============================================================================
