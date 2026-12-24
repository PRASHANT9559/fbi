-- ============================================================================
-- 13_financial_intelligence.sql — Normalised financial intelligence
-- ============================================================================
-- The master table keeps `upi_handles`, `ifsc_code`, `gstin_number` etc. for
-- exact FTS search. These tables hold transactional / linked detail that
-- cannot be represented as a comma-separated column.
-- ============================================================================

CREATE TABLE IF NOT EXISTS financial_import_batches (
    batch_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_ref      TEXT NOT NULL UNIQUE,
    source_code    TEXT,
    source_file    TEXT NOT NULL,
    file_hash      TEXT NOT NULL,
    total_rows     INTEGER NOT NULL DEFAULT 0 CHECK (total_rows >= 0),
    accepted_rows  INTEGER NOT NULL DEFAULT 0 CHECK (accepted_rows >= 0),
    rejected_rows  INTEGER NOT NULL DEFAULT 0 CHECK (rejected_rows >= 0),
    status         TEXT NOT NULL DEFAULT 'pending'
                   CHECK (status IN ('pending', 'validating', 'completed', 'failed', 'rolled_back')),
    imported_by    TEXT NOT NULL,
    started_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    finished_at    DATETIME,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(imported_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (accepted_rows + rejected_rows <= total_rows),
    CHECK (finished_at IS NULL OR finished_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_fin_batch_source ON financial_import_batches(source_code);
CREATE INDEX IF NOT EXISTS idx_fin_batch_status ON financial_import_batches(status);
CREATE INDEX IF NOT EXISTS idx_fin_batch_by     ON financial_import_batches(imported_by);

CREATE TABLE IF NOT EXISTS bank_accounts (
    account_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid              INTEGER NOT NULL,
    batch_id              INTEGER,
    bank_name             TEXT,
    account_number_masked TEXT,                  -- never store a full account number here
    ifsc_code             TEXT,
    branch                TEXT,
    account_type          TEXT NOT NULL DEFAULT 'savings'
                          CHECK (account_type IN ('savings', 'current', 'salary', 'fixed', 'nre', 'other')),
    verified              INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
    data_source           TEXT,
    first_seen            DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen             DATETIME,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(batch_id) REFERENCES financial_import_batches(batch_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_bank_user  ON bank_accounts(user_uid);
CREATE INDEX IF NOT EXISTS idx_bank_ifsc  ON bank_accounts(ifsc_code);
CREATE INDEX IF NOT EXISTS idx_bank_batch ON bank_accounts(batch_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_bank_user_acct
    ON bank_accounts(user_uid, account_number_masked) WHERE account_number_masked IS NOT NULL;

CREATE TABLE IF NOT EXISTS upi_accounts (
    upi_account_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid          INTEGER,
    upi_handle        TEXT NOT NULL UNIQUE,
    provider          TEXT,                      -- ybl | okaxis | paytm | etc.
    linked_account_id INTEGER,
    verified          INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
    first_seen        DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen         DATETIME,
    data_source       TEXT,
    FOREIGN KEY(user_uid)          REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(linked_account_id) REFERENCES bank_accounts(account_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_upi_user           ON upi_accounts(user_uid);
CREATE INDEX IF NOT EXISTS idx_upi_linked_account ON upi_accounts(linked_account_id);

CREATE TABLE IF NOT EXISTS upi_transactions (
    txn_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id        INTEGER,
    sender_upi_id   INTEGER,
    receiver_upi_id INTEGER,
    amount          REAL NOT NULL,
    currency        TEXT NOT NULL DEFAULT 'INR',
    transacted_at   DATETIME,
    mode            TEXT NOT NULL DEFAULT 'p2p'
                    CHECK (mode IN ('p2p', 'merchant', 'cashout', 'refund', 'autopay', 'other')),
    reference_id    TEXT,
    sender_uid      INTEGER,
    receiver_uid    INTEGER,
    is_flagged      INTEGER NOT NULL DEFAULT 0 CHECK (is_flagged IN (0, 1)),
    flag_reason     TEXT CHECK (flag_reason IS NULL OR flag_reason IN ('circular', 'funnel', 'smurfing', 'layering', 'other')),
    source          TEXT,                        -- real CDR/UPI statement only
    source_hash     TEXT,
    notes           TEXT,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id)        REFERENCES financial_import_batches(batch_id) ON DELETE SET NULL,
    FOREIGN KEY(sender_upi_id)   REFERENCES upi_accounts(upi_account_id) ON DELETE SET NULL,
    FOREIGN KEY(receiver_upi_id) REFERENCES upi_accounts(upi_account_id) ON DELETE SET NULL,
    FOREIGN KEY(sender_uid)      REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(receiver_uid)    REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    CHECK (amount > 0),
    CHECK (sender_upi_id IS NOT NULL OR receiver_upi_id IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_upi_txn_sender       ON upi_transactions(sender_upi_id);
CREATE INDEX IF NOT EXISTS idx_upi_txn_receiver     ON upi_transactions(receiver_upi_id);
CREATE INDEX IF NOT EXISTS idx_upi_txn_sender_uid   ON upi_transactions(sender_uid);
CREATE INDEX IF NOT EXISTS idx_upi_txn_receiver_uid ON upi_transactions(receiver_uid);
CREATE INDEX IF NOT EXISTS idx_upi_txn_time         ON upi_transactions(transacted_at);
CREATE INDEX IF NOT EXISTS idx_upi_txn_flagged      ON upi_transactions(is_flagged);
CREATE INDEX IF NOT EXISTS idx_upi_txn_ref          ON upi_transactions(reference_id);
CREATE INDEX IF NOT EXISTS idx_upi_txn_batch        ON upi_transactions(batch_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_upi_txn_ref_source
    ON upi_transactions(reference_id, source) WHERE reference_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS gst_profiles (
    gst_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid          INTEGER NOT NULL,
    batch_id          INTEGER,
    gstin             TEXT NOT NULL UNIQUE,
    legal_name        TEXT,
    turnover          REAL CHECK (turnover IS NULL OR turnover >= 0),
    financial_year    TEXT,
    registration_date TEXT,
    status            TEXT NOT NULL DEFAULT 'active'
                      CHECK (status IN ('active', 'cancelled', 'suspended', 'inactive')),
    data_source       TEXT,
    created_at        DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(batch_id) REFERENCES financial_import_batches(batch_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_gst_user  ON gst_profiles(user_uid);
CREATE INDEX IF NOT EXISTS idx_gst_batch ON gst_profiles(batch_id);

CREATE TABLE IF NOT EXISTS benami_assets (
    asset_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid             INTEGER NOT NULL,
    asset_type           TEXT CHECK (asset_type IS NULL OR asset_type IN ('bank', 'property', 'vehicle', 'business', 'other')),
    asset_value          REAL CHECK (asset_value IS NULL OR asset_value >= 0),
    asset_reference      TEXT,
    declared_owner_name  TEXT,
    beneficial_owner_uid INTEGER,
    mismatch_score       REAL CHECK (mismatch_score IS NULL OR (mismatch_score >= 0.0 AND mismatch_score <= 100.0)),
    evidence             TEXT,
    data_source          TEXT,
    status               TEXT NOT NULL DEFAULT 'pending'
                         CHECK (status IN ('pending', 'reviewed', 'confirmed', 'rejected')),
    created_at           DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)             REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(beneficial_owner_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_benami_user   ON benami_assets(user_uid);
CREATE INDEX IF NOT EXISTS idx_benami_owner  ON benami_assets(beneficial_owner_uid);
CREATE INDEX IF NOT EXISTS idx_benami_status ON benami_assets(status);

-- ============================================================================
-- Review recommendation: verification history for imported bank/UPI/GST data.
-- No row is created by the app itself.
-- ============================================================================

CREATE TABLE IF NOT EXISTS financial_verification_history (
    verification_id INTEGER PRIMARY KEY AUTOINCREMENT,
    resource_type   TEXT NOT NULL
                    CHECK (resource_type IN ('bank', 'upi', 'transaction', 'gst', 'benami')),
    resource_id     INTEGER,
    verified_by     TEXT NOT NULL,
    method          TEXT NOT NULL
                    CHECK (method IN ('document', 'bank_response', 'manual', 'cross_source')),
    outcome         TEXT NOT NULL
                    CHECK (outcome IN ('verified', 'rejected', 'inconclusive')),
    notes           TEXT,
    verified_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(verified_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_fin_verif_resource ON financial_verification_history(resource_type, resource_id);
CREATE INDEX IF NOT EXISTS idx_fin_verif_by       ON financial_verification_history(verified_by);
