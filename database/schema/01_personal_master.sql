-- ============================================================================
-- 01_personal_master.sql
-- TABLE 1 + indexes + FTS5 + sync triggers. Personal, telecom, address, government IDs, social/digital and financial columns are flattened here; the rest lives in zstd_payload.
-- ============================================================================

-- TABLE 1: indian_user_master (Hybrid Design — 50+ columns flattened)

-- ============================================================================

-- Fixed columns for fast exact search + indexed lookups

-- zstd_payload BLOB holds remaining flexible JSON (personal, social, financial, etc.)

-- ============================================================================



CREATE TABLE IF NOT EXISTS indian_user_master (

    -- 1. Unique Internal ID

    user_uid INTEGER PRIMARY KEY AUTOINCREMENT,



    -- 2. Personal & Family Details

    full_name TEXT,

    father_name TEXT,

    mother_name TEXT,

    spouse_name TEXT,

    dob TEXT,                    -- YYYY-MM-DD

    gender TEXT,                 -- M / F / O

    blood_group TEXT,

    marital_status TEXT,



    -- 3. Telecom & Contact Info

    primary_mobile TEXT,         -- 10-digit mobile (TEXT to preserve leading zeros)

    alt_mobile TEXT,             -- Secondary mobile

    whatsapp_number TEXT,

    truecaller_name TEXT,        -- Truecaller par kya naam dikhta hai

    telecom_operator TEXT,       -- Jio, Airtel, Vi, BSNL

    telecom_circle TEXT,         -- UP East, Delhi, etc.

    primary_email TEXT,

    alt_email TEXT,



    -- 4. Address & Geo-Location

    house_building TEXT,

    street_locality TEXT,

    landmark TEXT,

    village_city TEXT,

    tehsil_block TEXT,

    district TEXT,

    state TEXT,

    pincode TEXT,                -- TEXT to preserve leading zeros

    latitude REAL,

    longitude REAL,



    -- 5. Indian Government & Official IDs

    aadhaar_id TEXT,             -- Placeholder / Masked / Encrypted ID

    pan_number TEXT,             -- 10-char alphanumeric (e.g., ABCDE1234F)

    voter_epic_no TEXT,          -- Voter ID number

    driving_license_no TEXT,     -- DL number

    passport_no TEXT,

    ration_card_no TEXT,

    uan_epfo_no TEXT,            -- Job karne walon ka PF UAN number

    abha_health_id TEXT,         -- Ayushman Bharat Health Account



    -- 6. Social Media & Digital Footprint

    instagram_id TEXT,

    facebook_url TEXT,

    twitter_x_handle TEXT,

    linkedin_url TEXT,

    telegram_username TEXT,

    telegram_user_id TEXT,

    device_model TEXT,           -- e.g., OnePlus Nord CE 3 Lite

    device_os TEXT,              -- Android / iOS / Windows

    last_known_ip TEXT,



    -- 7. Financial, UPI & Utility Identifiers

    upi_handles TEXT,            -- Comma-separated (e.g., number@ybl, name@okaxis)

    bank_name TEXT,

    ifsc_code TEXT,

    gstin_number TEXT,           -- Agar koi business/shop hai

    income_bracket TEXT,



    -- 8. Education, Profession & Physical Assets

    qualification TEXT,          -- e.g., M.Sc, ITI, B.Tech

    occupation_role TEXT,

    company_organization TEXT,

    vehicle_rc_numbers TEXT,     -- Bike/Car registration (e.g., UP42XXXXXX)

    electricity_consumer_no TEXT,

    lpg_consumer_id TEXT,



    -- 9. Metadata & Tracking

    data_sources TEXT,           -- Kis dataset se merge hua (e.g., Telecom, Truecaller, EPFO)

    shard_id INTEGER CHECK (shard_id IS NULL OR (shard_id > 0)),

    record_version INTEGER NOT NULL DEFAULT 1 CHECK (record_version >= 1),

    is_deleted INTEGER NOT NULL DEFAULT 0 CHECK (is_deleted IN (0, 1)),

    deleted_at DATETIME,

    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,



    -- 10. ZSTD Compressed JSON Payload (Flexible / Infinite Fields)

    -- Saara remaining personal, social media, vehicle, UPI data yahan store hoga

    zstd_payload BLOB,

    CHECK (gender IS NULL OR gender IN ('', 'M', 'F', 'O', 'U')),

    CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),

    CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0))

);



-- ============================================================================

-- INDEXES for Fast Exact Search

-- ============================================================================



CREATE INDEX IF NOT EXISTS idx_master_primary_mobile ON indian_user_master(primary_mobile);

CREATE INDEX IF NOT EXISTS idx_master_alt_mobile ON indian_user_master(alt_mobile);

CREATE INDEX IF NOT EXISTS idx_master_pan ON indian_user_master(pan_number);

CREATE INDEX IF NOT EXISTS idx_master_aadhaar ON indian_user_master(aadhaar_id);

CREATE INDEX IF NOT EXISTS idx_master_pincode ON indian_user_master(pincode);

CREATE INDEX IF NOT EXISTS idx_master_voter ON indian_user_master(voter_epic_no);

CREATE INDEX IF NOT EXISTS idx_master_driving ON indian_user_master(driving_license_no);

CREATE INDEX IF NOT EXISTS idx_master_state ON indian_user_master(state);

CREATE INDEX IF NOT EXISTS idx_master_city ON indian_user_master(village_city);

CREATE INDEX IF NOT EXISTS idx_master_operator ON indian_user_master(telecom_operator);

CREATE INDEX IF NOT EXISTS idx_master_updated_at ON indian_user_master(updated_at);

CREATE INDEX IF NOT EXISTS idx_master_full_name ON indian_user_master(full_name COLLATE NOCASE);

CREATE INDEX IF NOT EXISTS idx_master_father_name ON indian_user_master(father_name COLLATE NOCASE);

CREATE INDEX IF NOT EXISTS idx_master_primary_email ON indian_user_master(primary_email COLLATE NOCASE);

CREATE INDEX IF NOT EXISTS idx_master_alt_email ON indian_user_master(alt_email COLLATE NOCASE);

CREATE INDEX IF NOT EXISTS idx_master_whatsapp ON indian_user_master(whatsapp_number);

CREATE INDEX IF NOT EXISTS idx_master_district ON indian_user_master(district);

CREATE INDEX IF NOT EXISTS idx_master_gstin ON indian_user_master(gstin_number);

CREATE INDEX IF NOT EXISTS idx_master_vehicle_rc ON indian_user_master(vehicle_rc_numbers);

CREATE INDEX IF NOT EXISTS idx_master_active ON indian_user_master(user_uid) WHERE is_deleted = 0;



-- ============================================================================

-- FTS5 Virtual Table — Trigram Search (Naam, Email, Insta ID, Vehicle No, etc.)

-- ============================================================================



CREATE VIRTUAL TABLE IF NOT EXISTS records_fts USING fts5(

    search_text,

    tokenize = 'trigram',

    content = '',

    contentless_delete = 1

);



-- ============================================================================

-- Triggers to keep FTS5 in sync with indian_user_master

-- ============================================================================



CREATE TRIGGER IF NOT EXISTS ai_master AFTER INSERT ON indian_user_master BEGIN

    INSERT INTO records_fts(rowid, search_text) VALUES (

        new.user_uid,

        COALESCE(new.full_name, '') || ' ' ||

        COALESCE(new.father_name, '') || ' ' ||

        COALESCE(new.mother_name, '') || ' ' ||

        COALESCE(new.spouse_name, '') || ' ' ||

        COALESCE(new.primary_mobile, '') || ' ' ||

        COALESCE(new.alt_mobile, '') || ' ' ||

        COALESCE(new.whatsapp_number, '') || ' ' ||

        COALESCE(new.truecaller_name, '') || ' ' ||

        COALESCE(new.primary_email, '') || ' ' ||

        COALESCE(new.alt_email, '') || ' ' ||

        COALESCE(new.street_locality, '') || ' ' ||

        COALESCE(new.village_city, '') || ' ' ||

        COALESCE(new.district, '') || ' ' ||

        COALESCE(new.state, '') || ' ' ||

        COALESCE(new.pincode, '') || ' ' ||

        COALESCE(new.pan_number, '') || ' ' ||

        COALESCE(new.aadhaar_id, '') || ' ' ||

        COALESCE(new.passport_no, '') || ' ' ||

        COALESCE(new.ration_card_no, '') || ' ' ||

        COALESCE(new.uan_epfo_no, '') || ' ' ||

        COALESCE(new.abha_health_id, '') || ' ' ||

        COALESCE(new.instagram_id, '') || ' ' ||

        COALESCE(new.facebook_url, '') || ' ' ||

        COALESCE(new.twitter_x_handle, '') || ' ' ||

        COALESCE(new.linkedin_url, '') || ' ' ||

        COALESCE(new.telegram_username, '') || ' ' ||

        COALESCE(new.voter_epic_no, '') || ' ' ||

        COALESCE(new.driving_license_no, '') || ' ' ||

        COALESCE(new.vehicle_rc_numbers, '') || ' ' ||

        COALESCE(new.upi_handles, '') || ' ' ||

        COALESCE(new.bank_name, '') || ' ' ||

        COALESCE(new.ifsc_code, '') || ' ' ||

        COALESCE(new.gstin_number, '') || ' ' ||

        COALESCE(new.company_organization, '') || ' ' ||

        COALESCE(new.device_model, '') || ' ' ||

        COALESCE(new.last_known_ip, '')

    );

END;



CREATE TRIGGER IF NOT EXISTS ad_master AFTER DELETE ON indian_user_master BEGIN

    DELETE FROM records_fts WHERE rowid = old.user_uid;

END;



CREATE TRIGGER IF NOT EXISTS au_master AFTER UPDATE OF

    full_name, father_name, mother_name, spouse_name,

    primary_mobile, alt_mobile, whatsapp_number, truecaller_name,

    primary_email, alt_email, street_locality, village_city,

    district, state, pincode, pan_number, aadhaar_id,

    passport_no, ration_card_no, uan_epfo_no, abha_health_id,

    instagram_id, facebook_url, twitter_x_handle, linkedin_url,

    telegram_username, voter_epic_no, driving_license_no,

    vehicle_rc_numbers, upi_handles, bank_name, ifsc_code,

    gstin_number, company_organization, device_model, last_known_ip

ON indian_user_master BEGIN

    DELETE FROM records_fts WHERE rowid = old.user_uid;

INSERT INTO records_fts(rowid, search_text) VALUES (

        new.user_uid,

        COALESCE(new.full_name, '') || ' ' ||

        COALESCE(new.father_name, '') || ' ' ||

        COALESCE(new.mother_name, '') || ' ' ||

        COALESCE(new.spouse_name, '') || ' ' ||

        COALESCE(new.primary_mobile, '') || ' ' ||

        COALESCE(new.alt_mobile, '') || ' ' ||

        COALESCE(new.whatsapp_number, '') || ' ' ||

        COALESCE(new.truecaller_name, '') || ' ' ||

        COALESCE(new.primary_email, '') || ' ' ||

        COALESCE(new.alt_email, '') || ' ' ||

        COALESCE(new.street_locality, '') || ' ' ||

        COALESCE(new.village_city, '') || ' ' ||

        COALESCE(new.district, '') || ' ' ||

        COALESCE(new.state, '') || ' ' ||

        COALESCE(new.pincode, '') || ' ' ||

        COALESCE(new.pan_number, '') || ' ' ||

        COALESCE(new.aadhaar_id, '') || ' ' ||

        COALESCE(new.passport_no, '') || ' ' ||

        COALESCE(new.ration_card_no, '') || ' ' ||

        COALESCE(new.uan_epfo_no, '') || ' ' ||

        COALESCE(new.abha_health_id, '') || ' ' ||

        COALESCE(new.instagram_id, '') || ' ' ||

        COALESCE(new.facebook_url, '') || ' ' ||

        COALESCE(new.twitter_x_handle, '') || ' ' ||

        COALESCE(new.linkedin_url, '') || ' ' ||

        COALESCE(new.telegram_username, '') || ' ' ||

        COALESCE(new.voter_epic_no, '') || ' ' ||

        COALESCE(new.driving_license_no, '') || ' ' ||

        COALESCE(new.vehicle_rc_numbers, '') || ' ' ||

        COALESCE(new.upi_handles, '') || ' ' ||

        COALESCE(new.bank_name, '') || ' ' ||

        COALESCE(new.ifsc_code, '') || ' ' ||

        COALESCE(new.gstin_number, '') || ' ' ||

        COALESCE(new.company_organization, '') || ' ' ||

        COALESCE(new.device_model, '') || ' ' ||

        COALESCE(new.last_known_ip, '')

    );

END;

CREATE TRIGGER IF NOT EXISTS trg_master_updated_at AFTER UPDATE OF

    full_name, father_name, mother_name, spouse_name, dob, gender, blood_group, marital_status,

    primary_mobile, alt_mobile, whatsapp_number, truecaller_name, telecom_operator, telecom_circle,

    primary_email, alt_email, house_building, street_locality, landmark, village_city, tehsil_block,

    district, state, pincode, latitude, longitude, aadhaar_id, pan_number, voter_epic_no,

    driving_license_no, passport_no, ration_card_no, uan_epfo_no, abha_health_id,

    instagram_id, facebook_url, twitter_x_handle, linkedin_url, telegram_username, telegram_user_id,

    device_model, device_os, last_known_ip, upi_handles, bank_name, ifsc_code, gstin_number,

    income_bracket, qualification, occupation_role, company_organization, vehicle_rc_numbers,

    electricity_consumer_no, lpg_consumer_id, data_sources, shard_id, is_deleted, deleted_at, zstd_payload

ON indian_user_master BEGIN

    UPDATE indian_user_master

       SET updated_at = CURRENT_TIMESTAMP,

           record_version = old.record_version + 1

     WHERE user_uid = new.user_uid;

END;



-- ============================================================================


-- Field-level PII sensitivity classification (for restricted views & masking)
CREATE TABLE IF NOT EXISTS field_classifications (
    classification_id INTEGER PRIMARY KEY AUTOINCREMENT,
    table_name        TEXT NOT NULL,
    field_name        TEXT NOT NULL,
    sensitivity_level TEXT NOT NULL DEFAULT 'internal'
                      CHECK (sensitivity_level IN ('public', 'internal', 'confidential', 'restricted')),
    mask_pattern      TEXT CHECK (mask_pattern IS NULL OR mask_pattern IN ('none', 'last4', 'mask', 'subnet', 'full', 'hash')),
    notes             TEXT,
    UNIQUE(table_name, field_name)
);

INSERT OR IGNORE INTO field_classifications(table_name, field_name, sensitivity_level, mask_pattern, notes) VALUES
    ('indian_user_master', 'aadhaar_id',         'restricted',   'last4',  'Unique national biometric ID'),
    ('indian_user_master', 'pan_number',         'restricted',   'last4',  'Taxpayer PAN identifier'),
    ('indian_user_master', 'passport_no',        'restricted',   'last4',  'Travel document identifier'),
    ('indian_user_master', 'driving_license_no', 'restricted',   'last4',  'Licence identifier'),
    ('indian_user_master', 'upi_handles',        'confidential', 'mask',   'Payment handle'),
    ('indian_user_master', 'primary_mobile',     'confidential', 'last4',  'Subscriber MSISDN'),
    ('indian_user_master', 'last_known_ip',      'confidential', 'subnet', 'Network IP address'),
    ('indian_user_master', 'full_name',          'internal',     'none',   'Subject display name');
