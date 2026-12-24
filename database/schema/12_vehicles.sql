-- ============================================================================
-- 12_vehicles.sql — Vehicle / RC intelligence
-- ============================================================================
-- Keeps the legacy flattened `indian_user_master.vehicle_rc_numbers` column
-- untouched (FTS + Rust queries depend on it). This is the normalised,
-- queryable layer for registration, insurance, ownership and status.
-- ============================================================================

CREATE TABLE IF NOT EXISTS vehicles (
    vehicle_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid            INTEGER NOT NULL,
    registration_no     TEXT NOT NULL,
    vehicle_type        TEXT NOT NULL DEFAULT 'bike'
                        CHECK (vehicle_type IN ('bike', 'car', 'commercial', 'tractor', 'other')),
    make                TEXT,
    model               TEXT,
    color               TEXT,
    registration_date   TEXT,                      -- YYYY-MM-DD
    registration_state  TEXT,
    rto_code            TEXT,
    chassis_no_masked   TEXT,
    engine_no_masked    TEXT,
    fuel_type           TEXT CHECK (fuel_type IS NULL OR fuel_type IN ('petrol', 'diesel', 'cng', 'ev', 'hybrid', 'other')),
    insurance_company   TEXT,
    insurance_policy_no TEXT,
    insurance_expiry    TEXT,
    fitness_expiry      TEXT,
    puc_expiry          TEXT,
    rc_status           TEXT NOT NULL DEFAULT 'active'
                        CHECK (rc_status IN ('active', 'suspended', 'blacklisted', 'stolen', 'scrapped')),
    owner_name          TEXT,
    data_source         TEXT,
    first_seen          DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_seen           DATETIME,
    notes               TEXT,
    created_at          DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    UNIQUE(user_uid, registration_no)
);

CREATE INDEX IF NOT EXISTS idx_vehicle_reg       ON vehicles(registration_no);
CREATE INDEX IF NOT EXISTS idx_vehicle_user      ON vehicles(user_uid);
CREATE INDEX IF NOT EXISTS idx_vehicle_type      ON vehicles(vehicle_type);
CREATE INDEX IF NOT EXISTS idx_vehicle_status    ON vehicles(rc_status);
CREATE INDEX IF NOT EXISTS idx_vehicle_insurance ON vehicles(insurance_expiry);

CREATE TRIGGER IF NOT EXISTS trg_vehicles_updated_at
AFTER UPDATE OF registration_no, vehicle_type, make, model, color, registration_date,
    registration_state, rto_code, chassis_no_masked, engine_no_masked, fuel_type,
    insurance_company, insurance_policy_no, insurance_expiry, fitness_expiry, puc_expiry,
    rc_status, owner_name, data_source, last_seen, notes ON vehicles
BEGIN
    UPDATE vehicles
       SET updated_at = CURRENT_TIMESTAMP
     WHERE vehicle_id = new.vehicle_id;
END;

CREATE TABLE IF NOT EXISTS vehicle_ownership_history (
    ownership_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id     INTEGER NOT NULL,
    user_uid       INTEGER NOT NULL,
    owner_name     TEXT,
    ownership_from TEXT,
    ownership_to   TEXT,
    transfer_mode  TEXT CHECK (transfer_mode IS NULL OR transfer_mode IN ('sale', 'gift', 'inheritance', 'seized', 'auction', 'other')),
    source         TEXT,
    recorded_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    CHECK (ownership_to IS NULL OR ownership_from IS NULL OR ownership_to >= ownership_from)
);

CREATE INDEX IF NOT EXISTS idx_vehicle_owner_vehicle ON vehicle_ownership_history(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_vehicle_owner_user    ON vehicle_ownership_history(user_uid);

-- ============================================================================
-- Review recommendation: vehicle records carry verification and quality
-- history so a stale RC/insurance value is never silently trusted.
-- ============================================================================

CREATE TABLE IF NOT EXISTS vehicle_record_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id  INTEGER NOT NULL,
    reviewer_id TEXT NOT NULL,
    decision    TEXT NOT NULL
                CHECK (decision IN ('verified', 'flagged', 'corrected', 'rejected')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(vehicle_id)  REFERENCES vehicles(vehicle_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewer_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_vehicle_review_vehicle  ON vehicle_record_reviews(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_vehicle_review_result   ON vehicle_record_reviews(decision);
CREATE INDEX IF NOT EXISTS idx_vehicle_review_reviewer ON vehicle_record_reviews(reviewer_id);

CREATE TABLE IF NOT EXISTS vehicle_data_quality (
    quality_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicle_id  INTEGER NOT NULL,
    field_name  TEXT NOT NULL,
    issue_type  TEXT NOT NULL
                CHECK (issue_type IN ('missing', 'invalid', 'stale', 'conflict')),
    severity    TEXT NOT NULL DEFAULT 'medium'
                CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    detail      TEXT,
    status      TEXT NOT NULL DEFAULT 'open'
                CHECK (status IN ('open', 'resolved', 'ignored')),
    detected_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_vehicle_dq_vehicle ON vehicle_data_quality(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_vehicle_dq_status  ON vehicle_data_quality(status);
