-- ============================================================================
-- 05_finance.sql
-- Financial identifiers (upi_handles, bank_name, ifsc_code, gstin_number,
-- income_bracket, vehicle/utility IDs) are flattened in indian_user_master.
-- This file provides a convenience view plus the normalised crypto layer.
-- Extra fiat-finance fields belong in zstd_payload / 13_financial_intelligence.
--
-- NOTE ON ORDER: crypto tables reference indian_user_master (01), while
-- financial_data_imports / financial_review_history reference data_sources (10)
-- and user_roles (06), which are declared later (SQLite resolves FKs at DML time).
-- Tables are declared BEFORE the views.
-- ============================================================================

-- Cryptocurrency wallets / addresses -----------------------------------------

CREATE TABLE IF NOT EXISTS crypto_wallets (
    wallet_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid     INTEGER NOT NULL,
    chain        TEXT NOT NULL DEFAULT 'BTC'
                 CHECK (chain IN ('BTC', 'ETH', 'TRON', 'USDT', 'SOL', 'MATIC', 'BNB', 'other')),
    address      TEXT NOT NULL,
    exchange     TEXT,
    label        TEXT,
    risk_flag    TEXT NOT NULL DEFAULT 'unknown'
                 CHECK (risk_flag IN ('unknown', 'clean', 'sanctioned', 'mixer')),
    first_seen         DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen          DATETIME,
    data_source        TEXT,                       -- real chain/exchange feed only
    cached_balance     REAL CHECK (cached_balance IS NULL OR cached_balance >= 0),
    cached_balance_inr REAL CHECK (cached_balance_inr IS NULL OR cached_balance_inr >= 0),
    cached_tx_count    INTEGER CHECK (cached_tx_count IS NULL OR cached_tx_count >= 0),
    balance_source     TEXT,
    last_synced_at     DATETIME,
    notes              TEXT,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    UNIQUE(user_uid, chain, address)
);

CREATE INDEX IF NOT EXISTS idx_crypto_wallet_user  ON crypto_wallets(user_uid);
CREATE INDEX IF NOT EXISTS idx_crypto_wallet_addr  ON crypto_wallets(address);
CREATE INDEX IF NOT EXISTS idx_crypto_wallet_chain ON crypto_wallets(chain);
CREATE INDEX IF NOT EXISTS idx_crypto_wallet_risk  ON crypto_wallets(risk_flag);

CREATE TABLE IF NOT EXISTS crypto_transactions (
    txn_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    wallet_id     INTEGER NOT NULL,
    tx_hash       TEXT NOT NULL,
    from_address  TEXT,
    to_address    TEXT,
    asset         TEXT DEFAULT 'BTC',
    chain         TEXT NOT NULL DEFAULT 'BTC'
                  CHECK (chain IN ('BTC', 'ETH', 'TRON', 'USDT', 'SOL', 'MATIC', 'BNB', 'other')),
    amount        REAL NOT NULL,
    value_inr     REAL CHECK (value_inr IS NULL OR value_inr >= 0),
    transacted_at DATETIME,
    direction     TEXT NOT NULL DEFAULT 'incoming'
                  CHECK (direction IN ('incoming', 'outgoing', 'swap')),
    source        TEXT,
    source_hash   TEXT,
    is_flagged    INTEGER NOT NULL DEFAULT 0 CHECK (is_flagged IN (0, 1)),
    flag_reason   TEXT CHECK (flag_reason IS NULL OR flag_reason IN ('mixer', 'sanctioned', 'structuring', 'rapid_move', 'other')),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(wallet_id) REFERENCES crypto_wallets(wallet_id) ON DELETE CASCADE,
    UNIQUE(chain, tx_hash),
    CHECK (amount >= 0)
);

CREATE INDEX IF NOT EXISTS idx_crypto_txn_wallet ON crypto_transactions(wallet_id);
CREATE INDEX IF NOT EXISTS idx_crypto_txn_hash   ON crypto_transactions(tx_hash);
CREATE INDEX IF NOT EXISTS idx_crypto_txn_from   ON crypto_transactions(from_address);
CREATE INDEX IF NOT EXISTS idx_crypto_txn_to     ON crypto_transactions(to_address);
CREATE INDEX IF NOT EXISTS idx_crypto_txn_time   ON crypto_transactions(transacted_at);
CREATE INDEX IF NOT EXISTS idx_crypto_txn_flag   ON crypto_transactions(is_flagged);

CREATE TABLE IF NOT EXISTS crypto_exchange_accounts (
    exchange_account_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid            INTEGER NOT NULL,
    exchange_name       TEXT NOT NULL,
    account_ref_masked  TEXT NOT NULL,             -- never a full KYC/account id
    kyc_status          TEXT NOT NULL DEFAULT 'unknown'
                        CHECK (kyc_status IN ('unknown', 'pending', 'verified', 'rejected')),
    linked_wallet_id    INTEGER,
    data_source         TEXT,
    first_seen          DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen           DATETIME,
    FOREIGN KEY(user_uid)         REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(linked_wallet_id) REFERENCES crypto_wallets(wallet_id) ON DELETE SET NULL,
    UNIQUE(user_uid, exchange_name, account_ref_masked)
);

CREATE INDEX IF NOT EXISTS idx_crypto_exchange_user   ON crypto_exchange_accounts(user_uid);
CREATE INDEX IF NOT EXISTS idx_crypto_exchange_wallet ON crypto_exchange_accounts(linked_wallet_id);

CREATE TABLE IF NOT EXISTS crypto_alerts (
    alert_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    wallet_id    INTEGER NOT NULL,
    alert_type   TEXT NOT NULL,                    -- sanctioned_hit | mixer_exposure | rapid_move
    severity     TEXT NOT NULL DEFAULT 'medium'
                 CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    detail       TEXT,
    detected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    source       TEXT,
    is_read      INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),
    action_taken TEXT,
    FOREIGN KEY(wallet_id) REFERENCES crypto_wallets(wallet_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_crypto_alert_wallet   ON crypto_alerts(wallet_id);
CREATE INDEX IF NOT EXISTS idx_crypto_alert_severity ON crypto_alerts(severity);

-- Views (declared after the tables they use) ---------------------------------

-- Financial view over the flattened master columns.
CREATE VIEW IF NOT EXISTS finance_profile AS
SELECT
    user_uid,
    full_name,
    upi_handles,
    bank_name,
    ifsc_code,
    gstin_number,
    income_bracket,
    vehicle_rc_numbers,
    electricity_consumer_no,
    lpg_consumer_id,
    data_sources,
    updated_at
FROM indian_user_master;

CREATE VIEW IF NOT EXISTS finance_profile_restricted AS
SELECT
    user_uid,
    full_name,
    bank_name,
    income_bracket,
    CASE WHEN upi_handles IS NOT NULL AND upi_handles <> '' THEN 'PRESENT' ELSE 'NONE' END AS upi_status,
    CASE WHEN gstin_number IS NOT NULL AND gstin_number <> '' THEN 'PRESENT' ELSE 'NONE' END AS gstin_status,
    data_sources,
    updated_at
FROM indian_user_master;

-- Crypto view: one row per wallet with its real transaction count.
CREATE VIEW IF NOT EXISTS crypto_profile AS
SELECT
    w.wallet_id,
    w.user_uid,
    w.chain,
    w.address,
    w.exchange,
    w.label,
    w.risk_flag,
    (SELECT COUNT(*) FROM crypto_transactions t WHERE t.wallet_id = w.wallet_id) AS txn_count,
    w.first_seen,
    w.last_seen,
    w.data_source,
    w.cached_balance,
    w.cached_balance_inr,
    w.cached_tx_count,
    w.balance_source,
    w.last_synced_at
FROM crypto_wallets w;

-- ============================================================================
-- Fiat-finance import provenance & review history (review recommendation).
-- Foreign keys reference tables that already exist at DML time.
-- ============================================================================

CREATE TABLE IF NOT EXISTS financial_data_imports (
    import_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid     INTEGER,
    source_code  TEXT,
    source_file  TEXT NOT NULL,
    source_hash  TEXT NOT NULL,
    import_type  TEXT NOT NULL DEFAULT 'statement'
                 CHECK (import_type IN ('bank', 'upi', 'gst', 'crypto', 'statement', 'other')),
    row_count    INTEGER NOT NULL DEFAULT 0 CHECK (row_count >= 0),
    status       TEXT NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'imported', 'partial', 'rejected')),
    imported_by  TEXT NOT NULL,
    imported_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(imported_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_fin_import_user   ON financial_data_imports(user_uid);
CREATE INDEX IF NOT EXISTS idx_fin_import_source ON financial_data_imports(source_code);
CREATE INDEX IF NOT EXISTS idx_fin_import_hash   ON financial_data_imports(source_hash);
CREATE INDEX IF NOT EXISTS idx_fin_import_status ON financial_data_imports(status);
CREATE INDEX IF NOT EXISTS idx_fin_import_by     ON financial_data_imports(imported_by);

CREATE TABLE IF NOT EXISTS financial_review_history (
    review_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER,
    resource_type TEXT NOT NULL
                  CHECK (resource_type IN ('wallet', 'bank', 'upi', 'gst', 'benami', 'transaction')),
    resource_id   INTEGER,
    reviewer_id   TEXT NOT NULL,
    outcome       TEXT NOT NULL
                  CHECK (outcome IN ('verified', 'flagged', 'corrected', 'rejected')),
    notes         TEXT,
    reviewed_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(reviewer_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_fin_review_user     ON financial_review_history(user_uid);
CREATE INDEX IF NOT EXISTS idx_fin_review_type     ON financial_review_history(resource_type, resource_id);
CREATE INDEX IF NOT EXISTS idx_fin_review_reviewer ON financial_review_history(reviewer_id);
