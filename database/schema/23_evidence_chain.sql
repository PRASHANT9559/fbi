-- ============================================================================
-- 23_evidence_chain.sql — P0 Immutable evidence custody & hash verification
-- ============================================================================

CREATE TABLE IF NOT EXISTS evidence_chain (
    evidence_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    attachment_id     INTEGER,
    case_id           INTEGER,
    user_uid          INTEGER,
    item_label        TEXT NOT NULL,
    sha256_hash       TEXT NOT NULL
                      CHECK (length(trim(sha256_hash)) >= 4 AND sha256_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    collected_by      TEXT NOT NULL,
    collected_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    custody_status    TEXT NOT NULL DEFAULT 'collected'
                      CHECK (custody_status IN ('collected', 'sealed', 'in_review', 'transferred', 'archived', 'disposed')),
    current_custodian TEXT NOT NULL,
    created_at        DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(attachment_id)     REFERENCES attachments(attachment_id) ON DELETE RESTRICT,
    FOREIGN KEY(case_id)           REFERENCES cases(case_id) ON DELETE RESTRICT,
    FOREIGN KEY(user_uid)          REFERENCES indian_user_master(user_uid) ON DELETE RESTRICT,
    FOREIGN KEY(collected_by)      REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(current_custodian) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (case_id IS NOT NULL OR user_uid IS NOT NULL OR attachment_id IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_evidence_case         ON evidence_chain(case_id);
CREATE INDEX IF NOT EXISTS idx_evidence_user         ON evidence_chain(user_uid);
CREATE INDEX IF NOT EXISTS idx_evidence_attach       ON evidence_chain(attachment_id);
CREATE INDEX IF NOT EXISTS idx_evidence_custodian    ON evidence_chain(current_custodian);
CREATE INDEX IF NOT EXISTS idx_evidence_collected_by ON evidence_chain(collected_by);
CREATE INDEX IF NOT EXISTS idx_evidence_hash         ON evidence_chain(sha256_hash);

CREATE TRIGGER IF NOT EXISTS trg_evidence_chain_protect_core
BEFORE UPDATE OF attachment_id, case_id, user_uid, item_label, sha256_hash, collected_by, collected_at, created_at ON evidence_chain
BEGIN
    SELECT RAISE(ABORT, 'evidence_chain core provenance fields are immutable');
END;

CREATE TRIGGER IF NOT EXISTS trg_evidence_chain_no_delete
BEFORE DELETE ON evidence_chain
BEGIN
    SELECT RAISE(ABORT, 'evidence_chain records cannot be deleted');
END;

CREATE TABLE IF NOT EXISTS evidence_verification (
    verification_id INTEGER PRIMARY KEY AUTOINCREMENT,
    evidence_id     INTEGER NOT NULL,
    expected_hash   TEXT NOT NULL
                    CHECK (length(trim(expected_hash)) >= 4 AND expected_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    actual_hash     TEXT NOT NULL
                    CHECK (length(trim(actual_hash)) >= 4 AND actual_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    matched         INTEGER NOT NULL CHECK (matched IN (0, 1)),
    verified_by     TEXT NOT NULL,
    method          TEXT NOT NULL DEFAULT 'sha256',
    verified_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    notes           TEXT,
    FOREIGN KEY(evidence_id) REFERENCES evidence_chain(evidence_id) ON DELETE RESTRICT,
    FOREIGN KEY(verified_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_ev_verif_item ON evidence_verification(evidence_id);
CREATE INDEX IF NOT EXISTS idx_ev_verif_by   ON evidence_verification(verified_by);

CREATE TRIGGER IF NOT EXISTS trg_ev_verif_no_update
BEFORE UPDATE ON evidence_verification
BEGIN
    SELECT RAISE(ABORT, 'evidence_verification log is immutable');
END;

CREATE TRIGGER IF NOT EXISTS trg_ev_verif_no_delete
BEFORE DELETE ON evidence_verification
BEGIN
    SELECT RAISE(ABORT, 'evidence_verification log is immutable');
END;

CREATE TABLE IF NOT EXISTS evidence_transfers (
    transfer_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    evidence_id    INTEGER NOT NULL,
    from_custodian TEXT NOT NULL,
    to_custodian   TEXT NOT NULL,
    reason         TEXT NOT NULL,
    transfer_hash  TEXT NOT NULL,
    handed_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    accepted_at    DATETIME,
    status         TEXT NOT NULL DEFAULT 'pending'
                   CHECK (status IN ('pending', 'accepted', 'rejected')),
    FOREIGN KEY(evidence_id)    REFERENCES evidence_chain(evidence_id) ON DELETE RESTRICT,
    FOREIGN KEY(from_custodian) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(to_custodian)   REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (from_custodian <> to_custodian),
    CHECK (accepted_at IS NULL OR accepted_at >= handed_at)
);

CREATE INDEX IF NOT EXISTS idx_ev_transfer_item ON evidence_transfers(evidence_id);
CREATE INDEX IF NOT EXISTS idx_ev_transfer_stat ON evidence_transfers(status);
CREATE INDEX IF NOT EXISTS idx_ev_transfer_from ON evidence_transfers(from_custodian);
CREATE INDEX IF NOT EXISTS idx_ev_transfer_to   ON evidence_transfers(to_custodian);

CREATE TRIGGER IF NOT EXISTS trg_ev_transfer_check_custodian
BEFORE INSERT ON evidence_transfers
BEGIN
    SELECT CASE
        WHEN (SELECT current_custodian FROM evidence_chain WHERE evidence_id = new.evidence_id) <> new.from_custodian
        THEN RAISE(ABORT, 'from_custodian must match current_custodian of evidence_chain')
    END;
END;

CREATE TRIGGER IF NOT EXISTS trg_ev_transfer_accept_sync
AFTER UPDATE OF status ON evidence_transfers
WHEN new.status = 'accepted' AND old.status <> 'accepted'
BEGIN
    UPDATE evidence_chain
       SET current_custodian = new.to_custodian,
           custody_status = 'transferred'
     WHERE evidence_id = new.evidence_id;
END;

CREATE TABLE IF NOT EXISTS evidence_hash_history (
    hash_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    evidence_id     INTEGER NOT NULL,
    sha256_hash     TEXT NOT NULL
                    CHECK (length(trim(sha256_hash)) >= 4 AND sha256_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    prev_entry_hash TEXT,
    algorithm       TEXT NOT NULL DEFAULT 'SHA-256',
    recorded_by     TEXT NOT NULL,
    recorded_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(evidence_id) REFERENCES evidence_chain(evidence_id) ON DELETE RESTRICT,
    FOREIGN KEY(recorded_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_ev_hash_item ON evidence_hash_history(evidence_id);
CREATE INDEX IF NOT EXISTS idx_ev_hash_by   ON evidence_hash_history(recorded_by);

CREATE TRIGGER IF NOT EXISTS trg_ev_hash_no_update
BEFORE UPDATE ON evidence_hash_history
BEGIN
    SELECT RAISE(ABORT, 'evidence_hash_history is immutable');
END;

CREATE TRIGGER IF NOT EXISTS trg_ev_hash_no_delete
BEFORE DELETE ON evidence_hash_history
BEGIN
    SELECT RAISE(ABORT, 'evidence_hash_history is immutable');
END;
