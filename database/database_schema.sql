-- ============================================================================
-- FBI Intelligence App — Database Schema (GENERATED — DO NOT EDIT BY HAND)
-- Source of truth: database/schema/*.sql
-- Regenerate with: python3 scripts/build_schema.py
-- ============================================================================
--
-- Order matters: pragmas -> personal master -> relationships -> identity ->
-- social -> finance -> team/security -> cases -> search/audit -> alerts ->
-- governance -> views -> 29_body_profile.sql (physical profile).
--

-- ===== 00_pragmas.sql =====
-- ============================================================================
-- 00_pragmas.sql
-- Run first on every shard: WAL, page size and foreign keys.
-- ============================================================================

-- ============================================================================

-- FBI Intelligence App — Database Schema

-- Indian Citizen 360-Degree Master Profile (1.78 Billion Rows Ready)

-- ============================================================================



-- PRAGMA page_size MUST run before WAL / any page allocation, otherwise SQLite locks 4096.
PRAGMA page_size = 65536;

PRAGMA journal_mode = WAL;

PRAGMA synchronous = NORMAL;

PRAGMA cache_size = -64000;

PRAGMA temp_store = MEMORY;

PRAGMA busy_timeout = 5000;

PRAGMA journal_size_limit = 67108864;

PRAGMA foreign_keys = ON;

-- ============================================================================
-- Database configuration profiles & runtime diagnostics
-- Review recommendation: keep the runtime settings versioned and observable
-- instead of leaving PRAGMA values implicit and undocumented.
-- ============================================================================

CREATE TABLE IF NOT EXISTS database_config_profiles (
    profile_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    profile_code    TEXT NOT NULL UNIQUE,
    journal_mode    TEXT NOT NULL DEFAULT 'WAL'
                    CHECK (journal_mode IN ('DELETE', 'TRUNCATE', 'PERSIST', 'MEMORY', 'WAL', 'OFF')),
    synchronous     TEXT NOT NULL DEFAULT 'NORMAL'
                    CHECK (synchronous IN ('OFF', 'NORMAL', 'FULL', 'EXTRA')),
    cache_kib       INTEGER NOT NULL DEFAULT -64000,
    page_size       INTEGER NOT NULL DEFAULT 65536 CHECK (page_size > 0),
    temp_store      TEXT NOT NULL DEFAULT 'MEMORY'
                    CHECK (temp_store IN ('DEFAULT', 'FILE', 'MEMORY')),
    busy_timeout_ms INTEGER NOT NULL DEFAULT 5000 CHECK (busy_timeout_ms >= 0),
    foreign_keys    INTEGER NOT NULL DEFAULT 1 CHECK (foreign_keys IN (0, 1)),
    is_active       INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
    description     TEXT,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_db_config_single_active
    ON database_config_profiles(is_active) WHERE is_active = 1;

INSERT OR IGNORE INTO database_config_profiles
    (profile_code, journal_mode, synchronous, cache_kib, page_size, temp_store, busy_timeout_ms, foreign_keys, is_active, description)
VALUES
    ('field_default', 'WAL', 'NORMAL', -64000, 65536, 'MEMORY', 5000, 1, 1, 'Offline field shard default');

CREATE TABLE IF NOT EXISTS runtime_diagnostics (
    diagnostic_id INTEGER PRIMARY KEY AUTOINCREMENT,
    profile_code  TEXT,
    metric_name   TEXT NOT NULL,
    metric_value  TEXT,
    observed_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(profile_code) REFERENCES database_config_profiles(profile_code) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_runtime_diag_profile ON runtime_diagnostics(profile_code);
CREATE INDEX IF NOT EXISTS idx_runtime_diag_time   ON runtime_diagnostics(observed_at);

-- ===== 01_personal_master.sql =====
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

-- ===== 02_relationship.sql =====
-- ============================================================================
-- 02_relationship.sql
-- TABLE 12 relation_types + seeds, TABLE 13 family_relationships, TABLE 28 relation_validity.
-- ============================================================================

-- TABLE 12: relation_types (Indian Family Relationship Taxonomy — Expandable)

-- ============================================================================

-- Fixed ENUM nahi hai: koi bhi naya relation_code runtime par INSERT kar sakte ho.

-- 'other' catch-all hai — isko family_relationships.custom_label ke saath use karo.

-- reciprocal_code ulta relation store karta hai (chacha -> bhatija).

-- ============================================================================



CREATE TABLE IF NOT EXISTS relation_types (

    relation_code   TEXT PRIMARY KEY,           -- chacha, mama, chachi, other, ...

    label_hi        TEXT,                       -- चाचा

    label_en        TEXT,                       -- paternal uncle

    category        TEXT DEFAULT 'blood'
                    CHECK (category IN ('blood', 'in-law', 'step', 'social', 'other')), -- blood | in-law | step | social | other

    reciprocal_code TEXT,                       -- ulta relation (chacha -> bhatija)

    is_custom       INTEGER DEFAULT 0 CHECK (is_custom IN (0, 1)), -- 1 = user-defined relation

    FOREIGN KEY(reciprocal_code) REFERENCES relation_types(relation_code) ON DELETE SET NULL ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_relation_category   ON relation_types(category);

CREATE INDEX IF NOT EXISTS idx_relation_reciprocal ON relation_types(reciprocal_code);



-- Seed: common Indian relationships.

-- Pehle sab codes NULL reciprocal ke saath insert hote hain (FK-safe),

-- phir niche UPDATE se mappings set ki jaati hain.

INSERT OR IGNORE INTO relation_types

    (relation_code, label_hi, label_en, category, reciprocal_code, is_custom) VALUES

    ('other',    'अन्य',     'Other / Custom',                    'other',   NULL, 0),

    ('father',   'पिता',     'Father',                            'blood',   NULL, 0),

    ('mother',   'माता',     'Mother',                            'blood',   NULL, 0),

    ('spouse',   'पति/पत्नी', 'Husband / Wife',                    'in-law',  NULL, 0),

    ('son',      'बेटा',     'Son',                               'blood',   NULL, 0),

    ('daughter', 'बेटी',     'Daughter',                          'blood',   NULL, 0),

    ('bhai',     'भाई',      'Brother',                           'blood',   NULL, 0),

    ('behen',    'बहन',      'Sister',                            'blood',   NULL, 0),

    ('chacha',   'चाचा',     'Father''s brother (paternal uncle)', 'blood',   NULL, 0),

    ('chachi',   'चाची',     'Father''s brother''s wife',         'in-law',  NULL, 0),

    ('mama',     'मामा',     'Mother''s brother (maternal uncle)', 'blood',   NULL, 0),

    ('mami',     'मामी',     'Mother''s brother''s wife',         'in-law',  NULL, 0),

    ('phupha',   'फुफा',     'Father''s sister''s husband',       'in-law',  NULL, 0),

    ('bua',      'बुआ',      'Father''s sister',                  'blood',   NULL, 0),

    ('mausi',    'मौसी',     'Mother''s sister',                  'blood',   NULL, 0),

    ('mausa',    'मौसा',     'Mother''s sister''s husband',       'in-law',  NULL, 0),

    ('bhabhi',   'भाभी',     'Brother''s wife',                   'in-law',  NULL, 0),

    ('devar',    'देवर',     'Husband''s younger brother',        'in-law',  NULL, 0),

    ('jija',     'जीजा',     'Sister''s husband',                 'in-law',  NULL, 0),

    ('sali',     'साली',     'Wife''s sister',                    'in-law',  NULL, 0),

    ('sasur',    'ससुर',     'Father-in-law',                     'in-law',  NULL, 0),

    ('saas',     'सास',      'Mother-in-law',                     'in-law',  NULL, 0),

    ('bahu',     'बहू',      'Daughter-in-law',                   'in-law',  NULL, 0),

    ('bhatija',  'भतीजा',    'Brother''s son (nephew)',           'blood',   NULL, 0),

    ('bhatiji',  'भतीजी',    'Brother''s daughter (niece)',       'blood',   NULL, 0),

    ('bhanja',   'भानजा',    'Sister''s son (nephew)',            'blood',   NULL, 0),

    ('bhanji',   'भानजी',    'Sister''s daughter (niece)',        'blood',   NULL, 0),

    ('dada',     'दादा',      'Father''s father (paternal grandfather)', 'blood', NULL, 0),

    ('dadi',     'दादी',      'Father''s mother (paternal grandmother)', 'blood', NULL, 0),

    ('nana',     'नाना',      'Mother''s father (maternal grandfather)', 'blood', NULL, 0),

    ('nani',     'नानी',      'Mother''s mother (maternal grandmother)', 'blood', NULL, 0),

    ('pota',     'पोता',      'Son''s son (paternal grandson)',      'blood',   NULL, 0),

    ('poti',     'पोती',      'Son''s daughter (paternal granddaughter)', 'blood', NULL, 0),

    ('nati',     'नाती',      'Daughter''s son (maternal grandson)', 'blood',   NULL, 0),

    ('natin',    'नातिन',     'Daughter''s daughter (maternal granddaughter)', 'blood', NULL, 0),

    ('tau',      'ताऊ',       'Father''s elder brother',           'blood',   NULL, 0),

    ('tai',      'ताई',       'Father''s elder brother''s wife',   'in-law',  NULL, 0),

    ('jeth',     'जेठ',       'Husband''s elder brother',          'in-law',  NULL, 0),

    ('jethani',  'जेठानी',    'Husband''s elder brother''s wife',  'in-law',  NULL, 0),

    ('nanad',    'ननद',       'Husband''s sister',                 'in-law',  NULL, 0),

    ('nandoi',   'ननदोई',     'Husband''s sister''s husband',      'in-law',  NULL, 0),

    ('sala',     'साला',      'Wife''s brother',                   'in-law',  NULL, 0),

    ('damad',    'दामाद',     'Daughter''s husband (son-in-law)',  'in-law',  NULL, 0),

    ('sadhu',    'साढू',      'Wife''s sister''s husband',         'in-law',  NULL, 0),

    ('associate','सहयोगी',    'Known associate / acquaintance',    'social',  NULL, 0);



-- Reciprocal mappings (sab codes exist karne ke baad, FK-safe).

-- IS NULL guard: re-run par user-defined mapping overwrite nahi hota.

UPDATE relation_types SET reciprocal_code = 'son'      WHERE relation_code = 'father'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'daughter' WHERE relation_code = 'mother'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'spouse'   WHERE relation_code = 'spouse'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'father'   WHERE relation_code = 'son'      AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'mother'   WHERE relation_code = 'daughter' AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'behen'    WHERE relation_code = 'bhai'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhai'     WHERE relation_code = 'behen'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhatija'  WHERE relation_code = 'chacha'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhatiji'  WHERE relation_code = 'chachi'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhanja'   WHERE relation_code = 'mama'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhanji'   WHERE relation_code = 'mami'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhatija'  WHERE relation_code = 'phupha'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhatiji'  WHERE relation_code = 'bua'      AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhanji'   WHERE relation_code = 'mausi'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhanja'   WHERE relation_code = 'mausa'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'devar'    WHERE relation_code = 'bhabhi'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhabhi'   WHERE relation_code = 'devar'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'sali'     WHERE relation_code = 'jija'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'jija'     WHERE relation_code = 'sali'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bahu'     WHERE relation_code = 'sasur'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bahu'     WHERE relation_code = 'saas'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'sasur'    WHERE relation_code = 'bahu'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'chacha'   WHERE relation_code = 'bhatija'  AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'chachi'   WHERE relation_code = 'bhatiji'  AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'mama'     WHERE relation_code = 'bhanja'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'mami'     WHERE relation_code = 'bhanji'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'pota'     WHERE relation_code = 'dada'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'poti'     WHERE relation_code = 'dadi'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'nati'     WHERE relation_code = 'nana'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'natin'    WHERE relation_code = 'nani'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'dada'     WHERE relation_code = 'pota'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'dadi'     WHERE relation_code = 'poti'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'nana'     WHERE relation_code = 'nati'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'nani'     WHERE relation_code = 'natin'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhatija'  WHERE relation_code = 'tau'      AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhatiji'  WHERE relation_code = 'tai'      AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bahu'     WHERE relation_code = 'jeth'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'devar'    WHERE relation_code = 'jethani'  AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhabhi'   WHERE relation_code = 'nanad'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'bhabhi'   WHERE relation_code = 'nandoi'   AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'jija'     WHERE relation_code = 'sala'     AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'sasur'    WHERE relation_code = 'damad'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'sadhu'    WHERE relation_code = 'sadhu'    AND reciprocal_code IS NULL;

UPDATE relation_types SET reciprocal_code = 'associate' WHERE relation_code = 'associate' AND reciprocal_code IS NULL;



-- ============================================================================


-- TABLE 13: family_relationships (Generic Person-to-Person Relation Edges)

-- ============================================================================

-- related_user_uid nullable: agar relative master me nahi hai to relative_name se chalao.

-- relation_code='other' ho to custom_label zaroori hai (CHECK constraint).

-- Koi bhi naya relation do tarike se add ho sakta hai:

--   1) INSERT INTO relation_types(...) VALUES ('nana', 'नाना', ...);  -- clean

--   2) relation_code='other', custom_label='पड़ोसी'                  -- quick / one-off

-- ============================================================================



CREATE TABLE IF NOT EXISTS family_relationships (

    relation_id      INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid         INTEGER NOT NULL,           -- jiski profile hai

    related_user_uid INTEGER,                   -- agar relative bhi master me hai

    related_shard_id INTEGER CHECK (related_shard_id IS NULL OR (related_shard_id > 0)), -- cross-shard relative target

    relation_code    TEXT NOT NULL DEFAULT 'other',

    custom_label     TEXT,                       -- 'other' ke liye koi bhi relation name

    relative_name    TEXT,                       -- agar relative master me nahi hai

    relative_mobile  TEXT,

    notes            TEXT,

    data_source      TEXT,

    created_at       DATETIME DEFAULT CURRENT_TIMESTAMP,

    created_by       TEXT,

    FOREIGN KEY(user_uid)         REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,

    FOREIGN KEY(relation_code)    REFERENCES relation_types(relation_code) ON UPDATE CASCADE,

    CHECK (related_user_uid IS NOT NULL OR relative_name IS NOT NULL),

    CHECK (related_user_uid IS NULL OR related_user_uid > 0),

    CHECK (related_user_uid IS NULL OR related_shard_id IS NOT NULL OR related_user_uid <> user_uid),

    CHECK (relation_code <> 'other'

           OR (custom_label IS NOT NULL AND TRIM(custom_label) <> ''))

);



CREATE INDEX IF NOT EXISTS idx_rel_user   ON family_relationships(user_uid);

CREATE INDEX IF NOT EXISTS idx_rel_related ON family_relationships(related_user_uid);

CREATE INDEX IF NOT EXISTS idx_rel_code   ON family_relationships(relation_code);

CREATE INDEX IF NOT EXISTS idx_rel_mobile ON family_relationships(relative_mobile);

CREATE INDEX IF NOT EXISTS idx_rel_custom ON family_relationships(custom_label);

CREATE UNIQUE INDEX IF NOT EXISTS uq_rel_person_edge
    ON family_relationships(user_uid, COALESCE(related_shard_id, 0), related_user_uid, relation_code)
    WHERE related_user_uid IS NOT NULL;



-- ============================================================================


-- TABLE 28: relation_validity (Time-based validity of family relations)

-- ============================================================================



CREATE TABLE IF NOT EXISTS relation_validity (

    validity_id INTEGER PRIMARY KEY AUTOINCREMENT,

    relation_id INTEGER NOT NULL,

    valid_from  TEXT,               -- YYYY-MM-DD

    valid_to    TEXT,               -- NULL = abhi bhi valid

    status      TEXT NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'ended', 'disputed', 'historical')), -- active | ended | disputed | historical

    evidence    TEXT,

    recorded_by TEXT,

    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(relation_id) REFERENCES family_relationships(relation_id) ON DELETE CASCADE,

    CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_to >= valid_from)

);



CREATE INDEX IF NOT EXISTS idx_validity_relation ON relation_validity(relation_id);

CREATE INDEX IF NOT EXISTS idx_validity_status   ON relation_validity(status);

CREATE UNIQUE INDEX IF NOT EXISTS uq_validity_single_active
    ON relation_validity(relation_id) WHERE status = 'active';



-- ============================================================================

-- Review recommendation: a relationship claim needs attributable evidence and
-- a review decision. Neither table changes the existing family_relationships
-- rows; both only reference them.
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS relationship_evidence (
    evidence_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    relation_id   INTEGER NOT NULL,
    evidence_type TEXT NOT NULL
                  CHECK (evidence_type IN ('document', 'statement', 'cdr', 'photo', 'social', 'other')),
    source_code   TEXT,
    source_ref    TEXT,
    file_hash     TEXT,
    detail        TEXT,
    verified      INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
    collected_by  TEXT NOT NULL,
    collected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(relation_id) REFERENCES family_relationships(relation_id) ON DELETE CASCADE,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_rel_evidence_relation ON relationship_evidence(relation_id);
CREATE INDEX IF NOT EXISTS idx_rel_evidence_hash     ON relationship_evidence(file_hash);
CREATE INDEX IF NOT EXISTS idx_rel_evidence_source   ON relationship_evidence(source_code);

CREATE TABLE IF NOT EXISTS relationship_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    relation_id INTEGER NOT NULL,
    reviewer_id TEXT NOT NULL,
    decision    TEXT NOT NULL
                CHECK (decision IN ('confirmed', 'rejected', 'needs_followup', 'reopened')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(relation_id) REFERENCES family_relationships(relation_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewer_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_rel_review_relation ON relationship_reviews(relation_id);
CREATE INDEX IF NOT EXISTS idx_rel_review_decision ON relationship_reviews(decision);
CREATE INDEX IF NOT EXISTS idx_rel_review_reviewer ON relationship_reviews(reviewer_id);

-- ===== 03_identity.sql =====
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

-- ===== 04_social_media.sql =====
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

-- ===== 05_finance.sql =====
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

-- ===== 06_team_security.sql =====
-- ============================================================================
-- 06_team_security.sql
-- TABLE 11 user_roles, TABLE 25 device_sessions, TABLE 26 export_audit.
-- ============================================================================

-- TABLE 11: user_roles (Role-Based Access Control)

-- ============================================================================



CREATE TABLE IF NOT EXISTS user_roles (

    user_id      TEXT PRIMARY KEY,

    role         TEXT NOT NULL DEFAULT 'Viewer'
                 CHECK (role IN ('Admin', 'Analyst', 'Viewer')), -- Admin, Analyst, Viewer

    -- Legacy JSON array kept for backward compatibility; authoritative RBAC is in 24_access_control.sql.
    permissions  TEXT,

    is_active    INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),

    mfa_enrolled INTEGER NOT NULL DEFAULT 0 CHECK (mfa_enrolled IN (0, 1)),

    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,

    updated_at   DATETIME DEFAULT CURRENT_TIMESTAMP

);

CREATE TRIGGER IF NOT EXISTS trg_user_roles_updated_at
AFTER UPDATE OF role, permissions, is_active, mfa_enrolled ON user_roles
BEGIN
    UPDATE user_roles
       SET updated_at = CURRENT_TIMESTAMP
     WHERE user_id = new.user_id;
END;

INSERT OR IGNORE INTO user_roles(user_id, role, is_active, mfa_enrolled)
VALUES ('system', 'Admin', 1, 0);



-- ============================================================================


-- TABLE 25: device_sessions (Agent login / device binding)

-- ============================================================================



CREATE TABLE IF NOT EXISTS device_sessions (

    session_id INTEGER PRIMARY KEY AUTOINCREMENT,

    agent_id   TEXT NOT NULL,

    device_id  TEXT,

    ip_address TEXT,

    login_at   DATETIME DEFAULT CURRENT_TIMESTAMP,

    expires_at DATETIME,

    revoked    INTEGER NOT NULL DEFAULT 0 CHECK (revoked IN (0, 1)),

    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,

    CHECK (expires_at IS NULL OR expires_at >= login_at)

);



CREATE INDEX IF NOT EXISTS idx_session_agent  ON device_sessions(agent_id);

CREATE INDEX IF NOT EXISTS idx_session_device ON device_sessions(device_id);



-- ============================================================================


-- TABLE 26: export_audit (Dossier / graph / case export accountability)

-- ============================================================================



CREATE TABLE IF NOT EXISTS export_audit (

    export_id         INTEGER PRIMARY KEY AUTOINCREMENT,

    agent_id          TEXT NOT NULL,

    export_type       TEXT CHECK (export_type IS NULL OR export_type IN ('dossier', 'graph_image', 'case_board', 'csv', 'pdf')),

    target_type       TEXT CHECK (target_type IS NULL OR target_type IN ('record', 'case', 'graph', 'batch')),

    target_id         TEXT,

    file_hash         TEXT,

    encryption_key_id TEXT,

    record_count      INTEGER NOT NULL DEFAULT 0 CHECK (record_count >= 0),

    exported_at       DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_export_agent ON export_audit(agent_id);

CREATE INDEX IF NOT EXISTS idx_export_at    ON export_audit(exported_at);

CREATE INDEX IF NOT EXISTS idx_export_hash  ON export_audit(file_hash);

-- Login audit & security incidents ------------------------------------------
-- Note: login_audit.agent_id intentionally avoids FK to user_roles so failed logins
-- targeting unknown agent IDs can still be audited.

CREATE TABLE IF NOT EXISTS login_audit (
    login_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id    TEXT NOT NULL,
    device_id   TEXT,
    ip_address  TEXT,
    auth_method TEXT NOT NULL DEFAULT 'pin' CHECK (auth_method IN ('pin', 'decoy_pin', 'biometric', 'steganography', 'token')),
    outcome     TEXT NOT NULL CHECK (outcome IN ('success', 'failed', 'locked', 'decoy')),
    detail      TEXT,
    occurred_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_login_agent   ON login_audit(agent_id);
CREATE INDEX IF NOT EXISTS idx_login_time    ON login_audit(occurred_at);
CREATE INDEX IF NOT EXISTS idx_login_outcome ON login_audit(outcome, occurred_at);

CREATE TABLE IF NOT EXISTS security_incidents (
    incident_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id      TEXT,
    incident_type TEXT NOT NULL,
    severity      TEXT NOT NULL DEFAULT 'high' CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    description   TEXT NOT NULL,
    status        TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'investigating', 'resolved', 'false_positive')),
    detected_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    resolved_at   DATETIME,
    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (resolved_at IS NULL OR resolved_at >= detected_at)
);

CREATE INDEX IF NOT EXISTS idx_sec_inc_status ON security_incidents(status);
CREATE INDEX IF NOT EXISTS idx_sec_inc_agent  ON security_incidents(agent_id);

-- ============================================================================

-- ===== 07_cases.sql =====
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

-- ===== 08_search_audit.sql =====
-- ============================================================================
-- 08_search_audit.sql
-- TABLE 7 audit_log, TABLE 8 search_history, TABLE 9 saved_searches, TABLE 10 activity_log.
-- ============================================================================

-- TABLE 7: audit_log (Version History / Change Tracking)

-- ============================================================================



CREATE TABLE IF NOT EXISTS audit_log (

    audit_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_uid INTEGER NOT NULL,

    field_name TEXT NOT NULL,

    old_value TEXT,

    new_value TEXT,

    changed_by TEXT,

    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    change_reason TEXT,

    prev_hash TEXT,

    entry_hash TEXT,

    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE RESTRICT,

    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_audit_uid        ON audit_log(user_uid);

CREATE INDEX IF NOT EXISTS idx_audit_changed_at ON audit_log(changed_at);

CREATE INDEX IF NOT EXISTS idx_audit_changed_by ON audit_log(changed_by);

CREATE TRIGGER IF NOT EXISTS trg_audit_log_no_update
BEFORE UPDATE ON audit_log
BEGIN
    SELECT RAISE(ABORT, 'audit_log is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_log_no_delete
BEFORE DELETE ON audit_log
BEGIN
    SELECT RAISE(ABORT, 'audit_log is immutable and append-only');
END;



-- ============================================================================


-- TABLE 8: search_history (User Search Tracking)

-- ============================================================================



CREATE TABLE IF NOT EXISTS search_history (

    search_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_id TEXT NOT NULL,                     -- Agent who searched

    query_text TEXT NOT NULL,

    query_type TEXT CHECK (query_type IS NULL OR query_type IN ('normal', 'batch', 'reverse', 'fuzzy', 'cross-field', 'ocr', 'other')),

    results_count INTEGER NOT NULL DEFAULT 0 CHECK (results_count >= 0),

    search_time_ms INTEGER NOT NULL DEFAULT 0 CHECK (search_time_ms >= 0),

    is_redacted INTEGER NOT NULL DEFAULT 0 CHECK (is_redacted IN (0, 1)),

    expires_at DATETIME,

    searched_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_search_user ON search_history(user_id);

CREATE INDEX IF NOT EXISTS idx_search_searched_at ON search_history(searched_at);

CREATE INDEX IF NOT EXISTS idx_search_expires_at ON search_history(expires_at);



-- ============================================================================


-- TABLE 9: saved_searches (Bookmarked / Saved Search Queries)

-- ============================================================================



CREATE TABLE IF NOT EXISTS saved_searches (

    saved_id INTEGER PRIMARY KEY AUTOINCREMENT,

    user_id TEXT NOT NULL,

    search_name TEXT NOT NULL,

    query_text TEXT NOT NULL,

    filters TEXT,                              -- JSON filters

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,

    UNIQUE(user_id, search_name)

);



CREATE INDEX IF NOT EXISTS idx_saved_user ON saved_searches(user_id);



-- ============================================================================


-- TABLE 10: activity_log (Agent Activity / Accountability)

-- ============================================================================



CREATE TABLE IF NOT EXISTS activity_log (

    activity_id INTEGER PRIMARY KEY AUTOINCREMENT,

    agent_id TEXT NOT NULL,

    action TEXT NOT NULL
           CHECK (action IN ('searched', 'pinned', 'edited', 'viewed', 'exported', 'deleted', 'login', 'other')),

    target_type TEXT CHECK (target_type IS NULL OR target_type IN ('record', 'graph', 'case', 'dossier', 'alert', 'system')),

    target_id TEXT,

    details TEXT,

    ip_address TEXT,

    device_id TEXT,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_activity_agent ON activity_log(agent_id);

CREATE INDEX IF NOT EXISTS idx_activity_created ON activity_log(created_at);

-- Bookmarks / Favorites (feature #6) -----------------------------------------

CREATE TABLE IF NOT EXISTS bookmarks (
    bookmark_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id     TEXT NOT NULL,
    target_type TEXT NOT NULL CHECK (target_type IN ('record', 'case', 'graph', 'search')),
    target_id   TEXT NOT NULL,
    label       TEXT,
    notes       TEXT,
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    UNIQUE(user_id, target_type, target_id)
);

CREATE INDEX IF NOT EXISTS idx_bookmark_user   ON bookmarks(user_id);
CREATE INDEX IF NOT EXISTS idx_bookmark_target ON bookmarks(target_type, target_id);

-- ============================================================================

-- Review recommendation: archive old audit entries instead of deleting them,
-- and group agent actions into explicit sessions for accountability.
-- ----------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS audit_log_archive (
    archive_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    original_audit_id INTEGER,
    user_uid          INTEGER,
    field_name        TEXT,
    old_value         TEXT,
    new_value         TEXT,
    changed_by        TEXT,
    changed_at        DATETIME,
    archive_reason    TEXT,
    archived_at       DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_audit_archive_uid  ON audit_log_archive(user_uid);
CREATE INDEX IF NOT EXISTS idx_audit_archive_time ON audit_log_archive(archived_at);

CREATE TRIGGER IF NOT EXISTS trg_audit_archive_no_update
BEFORE UPDATE ON audit_log_archive
BEGIN
    SELECT RAISE(ABORT, 'audit_log_archive is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_audit_archive_no_delete
BEFORE DELETE ON audit_log_archive
BEGIN
    SELECT RAISE(ABORT, 'audit_log_archive is immutable and append-only');
END;

CREATE TABLE IF NOT EXISTS user_activity_sessions (
    session_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id      TEXT NOT NULL,
    started_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    ended_at      DATETIME,
    ip_address    TEXT,
    device_id     TEXT,
    actions_count INTEGER NOT NULL DEFAULT 0 CHECK (actions_count >= 0),
    status        TEXT NOT NULL DEFAULT 'active'
                  CHECK (status IN ('active', 'closed', 'expired', 'terminated')),
    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CHECK (ended_at IS NULL OR ended_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_activity_session_agent  ON user_activity_sessions(agent_id);
CREATE INDEX IF NOT EXISTS idx_activity_session_status ON user_activity_sessions(status);

-- ===== 09_alerts.sql =====
-- ============================================================================
-- 09_alerts.sql
-- TABLE 3 watchlist, TABLE 21 alerts — tripwire / geofence / anomaly events.
-- ============================================================================

-- TABLE 3: watchlist (Tripwire / Silent Alert)

-- ============================================================================



CREATE TABLE IF NOT EXISTS watchlist (

    watchlist_id INTEGER PRIMARY KEY AUTOINCREMENT,

    identifier TEXT NOT NULL,                  -- mobile, name, pan, aadhaar, etc.

    identifier_type TEXT NOT NULL
                    CHECK (identifier_type IN ('mobile', 'name', 'pan', 'aadhaar', 'address', 'email', 'vehicle', 'imei', 'upi', 'other')),

    tag TEXT,                                  -- "Suspect Alpha", "Watchlist", etc.

    added_by TEXT,

    added_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    active INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),

    FOREIGN KEY(added_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,

    UNIQUE(identifier, identifier_type)

);



CREATE INDEX IF NOT EXISTS idx_watchlist_identifier ON watchlist(identifier);

CREATE INDEX IF NOT EXISTS idx_watchlist_type       ON watchlist(identifier_type);

CREATE INDEX IF NOT EXISTS idx_watchlist_active     ON watchlist(identifier) WHERE active = 1;

CREATE INDEX IF NOT EXISTS idx_watchlist_added_by   ON watchlist(added_by);



-- Alert rules (declared before alerts so alerts.rule_id can reference them) ---

CREATE TABLE IF NOT EXISTS alert_rules (
    rule_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    rule_code      TEXT NOT NULL UNIQUE,
    rule_name      TEXT NOT NULL,
    alert_type     TEXT NOT NULL
                   CHECK (alert_type IN ('watchlist_hit', 'geofence', 'proximity', 'anomaly', 'sim_swap', 'tamper', 'other')),
    severity       TEXT NOT NULL DEFAULT 'medium' CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    condition_json TEXT,
    is_enabled     INTEGER NOT NULL DEFAULT 1 CHECK (is_enabled IN (0, 1)),
    created_by     TEXT,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_alert_rules_by ON alert_rules(created_by);



-- ============================================================================


-- TABLE 21: alerts (Tripwire / Geofence / Anomaly events)

-- ============================================================================



CREATE TABLE IF NOT EXISTS alerts (

    alert_id      INTEGER PRIMARY KEY AUTOINCREMENT,

    watchlist_id  INTEGER,

    rule_id       INTEGER,

    user_uid      INTEGER,

    identifier    TEXT,

    alert_type    TEXT NOT NULL
                  CHECK (alert_type IN ('watchlist_hit', 'geofence', 'proximity', 'anomaly', 'sim_swap', 'tamper', 'other')),

    severity      TEXT NOT NULL DEFAULT 'medium'
                  CHECK (severity IN ('low', 'medium', 'high', 'critical')),

    message       TEXT,

    is_read       INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),

    action_taken  TEXT,

    triggered_at  DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY(watchlist_id) REFERENCES watchlist(watchlist_id) ON DELETE SET NULL,

    FOREIGN KEY(rule_id)      REFERENCES alert_rules(rule_id) ON DELETE SET NULL,

    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE CASCADE

);



CREATE INDEX IF NOT EXISTS idx_alert_watch    ON alerts(watchlist_id);

CREATE INDEX IF NOT EXISTS idx_alert_rule     ON alerts(rule_id);

CREATE INDEX IF NOT EXISTS idx_alert_uid      ON alerts(user_uid);

CREATE INDEX IF NOT EXISTS idx_alert_unread   ON alerts(is_read);

CREATE INDEX IF NOT EXISTS idx_alert_severity ON alerts(severity);

-- Alert acknowledgements & history -------------------------------------------

CREATE TABLE IF NOT EXISTS alert_acknowledgements (
    ack_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    alert_id    INTEGER NOT NULL,
    acked_by    TEXT NOT NULL,
    notes       TEXT,
    acked_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(alert_id) REFERENCES alerts(alert_id) ON DELETE CASCADE,
    FOREIGN KEY(acked_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE(alert_id, acked_by)
);

CREATE INDEX IF NOT EXISTS idx_alert_ack_alert ON alert_acknowledgements(alert_id);
CREATE INDEX IF NOT EXISTS idx_alert_ack_by    ON alert_acknowledgements(acked_by);

CREATE TABLE IF NOT EXISTS alert_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    alert_id    INTEGER NOT NULL,
    old_state   TEXT CHECK (old_state IS NULL OR old_state IN ('new', 'read', 'acknowledged', 'investigating', 'resolved', 'dismissed')),
    new_state   TEXT NOT NULL CHECK (new_state IN ('new', 'read', 'acknowledged', 'investigating', 'resolved', 'dismissed')),
    changed_by  TEXT,
    changed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(alert_id)   REFERENCES alerts(alert_id) ON DELETE CASCADE,
    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_alert_hist_alert ON alert_history(alert_id);
CREATE INDEX IF NOT EXISTS idx_alert_hist_by    ON alert_history(changed_by);

-- ============================================================================

-- ===== 10_governance.sql =====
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

-- ===== 11_views.sql =====
-- ============================================================================
-- 11_views.sql
-- VIEW master_profile_360 — convenience 360-degree profile over indian_user_master.
-- ============================================================================

-- VIEW: master_profile_360 (Convenience View — All 7 Categories)

-- ============================================================================



CREATE VIEW IF NOT EXISTS master_profile_360 AS

SELECT

    m.user_uid,

    m.shard_id,

    m.full_name,

    m.father_name,

    m.mother_name,

    m.spouse_name,

    m.dob,

    m.gender,

    m.blood_group,

    m.marital_status,

    m.primary_mobile,

    m.alt_mobile,

    m.whatsapp_number,

    m.truecaller_name,

    m.telecom_operator,

    m.telecom_circle,

    m.primary_email,

    m.alt_email,

    m.house_building,

    m.street_locality,

    m.landmark,

    m.village_city,

    m.tehsil_block,

    m.district,

    m.state,

    m.pincode,

    m.latitude,

    m.longitude,

    m.aadhaar_id,

    m.pan_number,

    m.voter_epic_no,

    m.driving_license_no,

    m.passport_no,

    m.ration_card_no,

    m.uan_epfo_no,

    m.abha_health_id,

    m.instagram_id,

    m.facebook_url,

    m.twitter_x_handle,

    m.linkedin_url,

    m.telegram_username,

    m.telegram_user_id,

    m.device_model,

    m.device_os,

    m.last_known_ip,

    m.upi_handles,

    m.bank_name,

    m.ifsc_code,

    m.gstin_number,

    m.income_bracket,

    m.qualification,

    m.occupation_role,

    m.company_organization,

    m.vehicle_rc_numbers,

    m.electricity_consumer_no,

    m.lpg_consumer_id,

    m.data_sources,

    m.is_deleted,

    m.updated_at,

    COALESCE(fr.cnt, 0) AS family_link_count,

    COALESCE(al.cnt, 0) AS alias_count,

    COALESCE(cw.cnt, 0) AS crypto_wallet_count

FROM indian_user_master m
LEFT JOIN (SELECT user_uid, COUNT(*) AS cnt FROM family_relationships GROUP BY user_uid) fr
       ON fr.user_uid = m.user_uid
LEFT JOIN (SELECT user_uid, COUNT(*) AS cnt FROM aliases GROUP BY user_uid) al
       ON al.user_uid = m.user_uid
LEFT JOIN (SELECT user_uid, COUNT(*) AS cnt FROM crypto_wallets GROUP BY user_uid) cw
       ON cw.user_uid = m.user_uid;

-- Minimum-field restricted profile view (hides raw Aadhaar, PAN, passport, DL, UPI, IP)
CREATE VIEW IF NOT EXISTS master_profile_restricted AS
SELECT
    user_uid,
    full_name,
    gender,
    CASE
        WHEN length(primary_mobile) > 4 THEN 'XXXXXX' || substr(primary_mobile, -4)
        WHEN length(primary_mobile) > 0 THEN 'XXXX'
        ELSE ''
    END AS mobile_masked,
    village_city,
    district,
    state,
    pincode,
    CASE WHEN pan_number IS NOT NULL AND pan_number <> '' THEN 'PRESENT' ELSE 'NONE' END AS pan_status,
    CASE WHEN aadhaar_id IS NOT NULL AND aadhaar_id <> '' THEN 'PRESENT' ELSE 'NONE' END AS aadhaar_status,
    data_sources,
    updated_at
FROM indian_user_master
WHERE is_deleted = 0;

-- Case operational summary view (pre-aggregated JOINs instead of correlated scalar subqueries)
CREATE VIEW IF NOT EXISTS case_summary_view AS
SELECT
    c.case_id,
    c.case_name,
    c.status,
    c.priority,
    c.active,
    c.created_by,
    c.created_at,
    c.updated_at,
    COALESCE(cn.cnt, 0) AS node_count,
    COALESCE(ca.cnt, 0) AS active_agents,
    COALESCE(n.cnt, 0)  AS note_count,
    COALESCE(a.cnt, 0)  AS attachment_count
FROM cases c
LEFT JOIN (SELECT case_id, COUNT(*) AS cnt FROM case_nodes GROUP BY case_id) cn
       ON cn.case_id = c.case_id
LEFT JOIN (SELECT case_id, COUNT(*) AS cnt FROM case_assignments WHERE status = 'active' GROUP BY case_id) ca
       ON ca.case_id = c.case_id
LEFT JOIN (SELECT case_id, COUNT(*) AS cnt FROM notes GROUP BY case_id) n
       ON n.case_id = c.case_id
LEFT JOIN (SELECT case_id, COUNT(*) AS cnt FROM attachments GROUP BY case_id) a
       ON a.case_id = c.case_id;

-- ============================================================================

-- ===== 12_vehicles.sql =====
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

-- ===== 13_financial_intelligence.sql =====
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

-- ===== 14_communications.sql =====
-- ============================================================================
-- 14_communications.sql — CDR, SIM swap, IMEI and tower intelligence
-- ============================================================================
-- All rows must come from an imported CDR / operator file. No synthetic call
-- records are generated by the app.
-- ============================================================================

CREATE TABLE IF NOT EXISTS tower_cells (
    tower_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    cell_id     TEXT NOT NULL UNIQUE,
    operator    TEXT,
    circle      TEXT,
    latitude    REAL CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),
    longitude   REAL CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0)),
    address     TEXT,
    data_source TEXT,
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_tower_operator ON tower_cells(operator);
CREATE INDEX IF NOT EXISTS idx_tower_circle   ON tower_cells(circle);

CREATE TABLE IF NOT EXISTS communications_import_audit (
    audit_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    source_file   TEXT NOT NULL,
    source_hash   TEXT NOT NULL,
    record_type   TEXT NOT NULL
                  CHECK (record_type IN ('cdr', 'sim', 'imei', 'tower')),
    row_count     INTEGER NOT NULL DEFAULT 0 CHECK (row_count >= 0),
    accepted_rows INTEGER NOT NULL DEFAULT 0 CHECK (accepted_rows >= 0),
    rejected_rows INTEGER NOT NULL DEFAULT 0 CHECK (rejected_rows >= 0),
    operator      TEXT,
    imported_by   TEXT NOT NULL,
    status        TEXT NOT NULL DEFAULT 'imported'
                  CHECK (status IN ('validated', 'imported', 'rejected', 'rolled_back')),
    imported_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(imported_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (accepted_rows + rejected_rows <= row_count)
);

CREATE INDEX IF NOT EXISTS idx_comms_import_hash   ON communications_import_audit(source_hash);
CREATE INDEX IF NOT EXISTS idx_comms_import_type   ON communications_import_audit(record_type);
CREATE INDEX IF NOT EXISTS idx_comms_import_status ON communications_import_audit(status);
CREATE INDEX IF NOT EXISTS idx_comms_import_by     ON communications_import_audit(imported_by);

CREATE TABLE IF NOT EXISTS cdr_records (
    cdr_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id         INTEGER,
    user_uid        INTEGER,
    import_audit_id INTEGER,
    caller_number   TEXT NOT NULL,
    callee_number   TEXT NOT NULL,
    call_started_at DATETIME,
    duration_sec    INTEGER NOT NULL DEFAULT 0 CHECK (duration_sec >= 0),
    call_type       TEXT NOT NULL DEFAULT 'voice'
                    CHECK (call_type IN ('voice', 'sms', 'data', 'volte', 'other')),
    direction       TEXT NOT NULL DEFAULT 'outgoing'
                    CHECK (direction IN ('incoming', 'outgoing', 'missed', 'forwarded')),
    operator        TEXT,
    circle          TEXT,
    tower_id        INTEGER,
    source_file     TEXT,
    source_hash     TEXT,                          -- SHA-256 of the imported CSV
    imported_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(case_id)         REFERENCES cases(case_id) ON DELETE SET NULL,
    FOREIGN KEY(user_uid)        REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(import_audit_id) REFERENCES communications_import_audit(audit_id) ON DELETE SET NULL,
    FOREIGN KEY(tower_id)        REFERENCES tower_cells(tower_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_cdr_caller       ON cdr_records(caller_number);
CREATE INDEX IF NOT EXISTS idx_cdr_callee       ON cdr_records(callee_number);
CREATE INDEX IF NOT EXISTS idx_cdr_user         ON cdr_records(user_uid);
CREATE INDEX IF NOT EXISTS idx_cdr_case         ON cdr_records(case_id);
CREATE INDEX IF NOT EXISTS idx_cdr_tower        ON cdr_records(tower_id);
CREATE INDEX IF NOT EXISTS idx_cdr_import_audit ON cdr_records(import_audit_id);
CREATE INDEX IF NOT EXISTS idx_cdr_time         ON cdr_records(call_started_at);
CREATE INDEX IF NOT EXISTS idx_cdr_source       ON cdr_records(source_hash);
CREATE UNIQUE INDEX IF NOT EXISTS uq_cdr_dedup
    ON cdr_records(caller_number, callee_number, call_started_at, duration_sec, call_type, source_hash)
    WHERE call_started_at IS NOT NULL AND source_hash IS NOT NULL;

CREATE TABLE IF NOT EXISTS sim_events (
    sim_event_id INTEGER PRIMARY KEY AUTOINCREMENT,
    mobile       TEXT NOT NULL,
    user_uid     INTEGER,
    event_type   TEXT NOT NULL
                 CHECK (event_type IN ('ownership_change', 'operator_change', 'address_change', 'porting', 'sim_swap', 'other')),
    old_value    TEXT,
    new_value    TEXT,
    operator     TEXT,
    circle       TEXT,
    event_at     DATETIME,
    severity     TEXT NOT NULL DEFAULT 'medium'
                 CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    data_source  TEXT,
    detected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_sim_mobile   ON sim_events(mobile);
CREATE INDEX IF NOT EXISTS idx_sim_user     ON sim_events(user_uid);
CREATE INDEX IF NOT EXISTS idx_sim_type     ON sim_events(event_type);
CREATE INDEX IF NOT EXISTS idx_sim_severity ON sim_events(severity);

CREATE TABLE IF NOT EXISTS imei_devices (
    imei_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    imei         TEXT NOT NULL CHECK (length(imei) BETWEEN 14 AND 16 AND imei NOT GLOB '*[^0-9]*'),
    device_model TEXT,
    user_uid     INTEGER,
    mobile       TEXT,
    first_seen   DATETIME,
    last_seen    DATETIME,
    data_source  TEXT,
    notes        TEXT,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    CHECK (last_seen IS NULL OR first_seen IS NULL OR last_seen >= first_seen)
);

CREATE INDEX IF NOT EXISTS idx_imei_value ON imei_devices(imei);
CREATE INDEX IF NOT EXISTS idx_imei_user  ON imei_devices(user_uid);
CREATE UNIQUE INDEX IF NOT EXISTS uq_imei_user
    ON imei_devices(imei, user_uid) WHERE user_uid IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_imei_unassigned
    ON imei_devices(imei) WHERE user_uid IS NULL;

-- ============================================================================
-- Review recommendation: every CDR/SIM/IMEI/tower row must be traceable to an
-- authorised imported file, with integrity checks recorded separately.
-- ============================================================================

CREATE TABLE IF NOT EXISTS source_integrity_checks (
    check_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    source_hash    TEXT NOT NULL,
    check_type     TEXT NOT NULL
                   CHECK (check_type IN ('sha256', 'row_count', 'schema', 'chain')),
    expected_value TEXT,
    actual_value   TEXT,
    passed         INTEGER NOT NULL CHECK (passed IN (0, 1)),
    detail         TEXT,
    checked_by     TEXT NOT NULL,
    checked_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(checked_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_source_integrity_hash   ON source_integrity_checks(source_hash);
CREATE INDEX IF NOT EXISTS idx_source_integrity_passed ON source_integrity_checks(passed);
CREATE INDEX IF NOT EXISTS idx_source_integrity_by     ON source_integrity_checks(checked_by);

-- ===== 15_social_digital.sql =====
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

-- ===== 16_graph_analytics.sql =====
-- ============================================================================
-- 16_graph_analytics.sql — Snapshots, communities, edge history, predictions
-- ============================================================================
-- Probabilities and community labels here are only stored when a real engine
-- produced them. Empty tables are valid; the UI must not invent results.
-- ============================================================================

CREATE TABLE IF NOT EXISTS graph_snapshots (
    snapshot_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    seed_uid      INTEGER NOT NULL CHECK (seed_uid > 0),
    seed_shard_id INTEGER CHECK (seed_shard_id IS NULL OR (seed_shard_id > 0)),
    max_hops      INTEGER NOT NULL DEFAULT 2 CHECK (max_hops >= 0),
    node_count    INTEGER NOT NULL DEFAULT 0 CHECK (node_count >= 0),
    edge_count    INTEGER NOT NULL DEFAULT 0 CHECK (edge_count >= 0),
    algorithm     TEXT NOT NULL DEFAULT 'bfs'
                  CHECK (algorithm IN ('bfs', 'connected_components', 'ego', 'shortest_path', 'other')),
    source        TEXT DEFAULT 'sqlite_shards',
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(seed_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_snapshot_seed ON graph_snapshots(seed_uid);
CREATE INDEX IF NOT EXISTS idx_snapshot_time ON graph_snapshots(created_at);

CREATE TABLE IF NOT EXISTS community_memberships (
    membership_id INTEGER PRIMARY KEY AUTOINCREMENT,
    snapshot_id   INTEGER,
    community_id  TEXT NOT NULL,
    user_uid      INTEGER NOT NULL CHECK (user_uid > 0),
    shard_id      INTEGER CHECK (shard_id IS NULL OR (shard_id > 0)),
    algorithm     TEXT,                          -- honest name, e.g. connected_components
    role          TEXT NOT NULL DEFAULT 'member'
                  CHECK (role IN ('member', 'bridge', 'isolated', 'hub')),
    confidence    REAL CHECK (confidence IS NULL OR (confidence >= 0.0 AND confidence <= 1.0)),
    source        TEXT,
    recorded_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(snapshot_id) REFERENCES graph_snapshots(snapshot_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_community_snapshot ON community_memberships(snapshot_id);
CREATE INDEX IF NOT EXISTS idx_community_group    ON community_memberships(community_id);
CREATE INDEX IF NOT EXISTS idx_community_user     ON community_memberships(user_uid);
CREATE UNIQUE INDEX IF NOT EXISTS uq_community_member
    ON community_memberships(snapshot_id, community_id, user_uid)
    WHERE snapshot_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS graph_edge_history (
    edge_history_id INTEGER PRIMARY KEY AUTOINCREMENT,
    from_uid        INTEGER NOT NULL CHECK (from_uid > 0),
    from_shard_id   INTEGER CHECK (from_shard_id IS NULL OR (from_shard_id > 0)),
    to_uid          INTEGER NOT NULL CHECK (to_uid > 0),
    to_shard_id     INTEGER CHECK (to_shard_id IS NULL OR (to_shard_id > 0)),
    link_type       TEXT,                        -- SHARED_PHONE | SAME_FATHER | SAME_ADDRESS ...
    relation_code   TEXT,
    valid_from      TEXT,
    valid_to        TEXT,
    status          TEXT NOT NULL DEFAULT 'active'
                    CHECK (status IN ('active', 'ended', 'disputed', 'historical')),
    source          TEXT,
    recorded_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    -- from_uid lives in this shard; to_uid may live in another shard.
    FOREIGN KEY(from_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    CHECK (
        (from_shard_id IS NOT NULL AND to_shard_id IS NOT NULL AND from_shard_id <> to_shard_id)
        OR from_uid <> to_uid
    ),
    CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_to >= valid_from)
);

CREATE INDEX IF NOT EXISTS idx_edge_from   ON graph_edge_history(from_uid);
CREATE INDEX IF NOT EXISTS idx_edge_to     ON graph_edge_history(to_uid);
CREATE INDEX IF NOT EXISTS idx_edge_status ON graph_edge_history(status);

CREATE TABLE IF NOT EXISTS predicted_links (
    prediction_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    source_uid      INTEGER NOT NULL CHECK (source_uid > 0),
    source_shard_id INTEGER CHECK (source_shard_id IS NULL OR (source_shard_id > 0)),
    target_uid      INTEGER NOT NULL CHECK (target_uid > 0),
    target_shard_id INTEGER CHECK (target_shard_id IS NULL OR (target_shard_id > 0)),
    probability     REAL NOT NULL,
    evidence_json   TEXT,
    status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'confirmed', 'rejected')),
    reviewed_by     TEXT,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    -- source_uid lives in this shard; target_uid may live in another shard.
    FOREIGN KEY(source_uid)  REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (probability >= 0 AND probability <= 1),
    CHECK (
        (source_shard_id IS NOT NULL AND target_shard_id IS NOT NULL AND source_shard_id <> target_shard_id)
        OR source_uid <> target_uid
    )
);

CREATE INDEX IF NOT EXISTS idx_prediction_source ON predicted_links(source_uid);
CREATE INDEX IF NOT EXISTS idx_prediction_target ON predicted_links(target_uid);
CREATE INDEX IF NOT EXISTS idx_prediction_status ON predicted_links(status);
CREATE INDEX IF NOT EXISTS idx_prediction_by     ON predicted_links(reviewed_by);
CREATE UNIQUE INDEX IF NOT EXISTS uq_predicted_link_pair
    ON predicted_links(source_uid, COALESCE(source_shard_id, 0), target_uid, COALESCE(target_shard_id, 0));

CREATE TABLE IF NOT EXISTS graph_review_history (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    snapshot_id INTEGER NOT NULL,
    reviewed_by TEXT NOT NULL,
    verdict     TEXT NOT NULL CHECK (verdict IN ('approved', 'flagged', 'superseded')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(snapshot_id) REFERENCES graph_snapshots(snapshot_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_graph_review_snap ON graph_review_history(snapshot_id);
CREATE INDEX IF NOT EXISTS idx_graph_review_by   ON graph_review_history(reviewed_by);

CREATE TABLE IF NOT EXISTS prediction_evaluations (
    eval_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    prediction_id    INTEGER NOT NULL,
    evaluated_by     TEXT NOT NULL,
    verdict          TEXT NOT NULL CHECK (verdict IN ('confirmed', 'rejected', 'inconclusive')),
    confidence_after REAL CHECK (confidence_after >= 0 AND confidence_after <= 1),
    evidence_note    TEXT,
    evaluated_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(prediction_id) REFERENCES predicted_links(prediction_id) ON DELETE CASCADE,
    FOREIGN KEY(evaluated_by)  REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_pred_eval_pred ON prediction_evaluations(prediction_id);
CREATE INDEX IF NOT EXISTS idx_pred_eval_by   ON prediction_evaluations(evaluated_by);

-- ===== 17_field_ops.sql =====
-- ============================================================================
-- 17_field_ops.sql — Geofences, GPS pins, proximity events, field reports
-- ============================================================================

CREATE TABLE IF NOT EXISTS geofences (
    geofence_id INTEGER PRIMARY KEY AUTOINCREMENT,
    name        TEXT NOT NULL,
    center_lat  REAL NOT NULL CHECK (center_lat >= -90.0 AND center_lat <= 90.0),
    center_lng  REAL NOT NULL CHECK (center_lng >= -180.0 AND center_lng <= 180.0),
    radius_m    INTEGER NOT NULL DEFAULT 1000,
    created_by  TEXT,
    active      INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (radius_m > 0)
);

CREATE INDEX IF NOT EXISTS idx_geofence_active ON geofences(active);
CREATE INDEX IF NOT EXISTS idx_geofence_by     ON geofences(created_by);

CREATE TABLE IF NOT EXISTS geofence_hits (
    hit_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    geofence_id INTEGER NOT NULL,
    user_uid    INTEGER,
    latitude    REAL CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),
    longitude   REAL CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0)),
    distance_m  REAL CHECK (distance_m IS NULL OR distance_m >= 0),
    detected_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    severity    TEXT NOT NULL DEFAULT 'medium'
                CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    source      TEXT,
    FOREIGN KEY(geofence_id) REFERENCES geofences(geofence_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_geohit_fence  ON geofence_hits(geofence_id);
CREATE INDEX IF NOT EXISTS idx_geohit_user   ON geofence_hits(user_uid);
CREATE INDEX IF NOT EXISTS idx_geohit_coords ON geofence_hits(latitude, longitude);

CREATE TABLE IF NOT EXISTS gps_pins (
    pin_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid    INTEGER,
    case_id     INTEGER,
    latitude    REAL NOT NULL CHECK (latitude >= -90.0 AND latitude <= 90.0),
    longitude   REAL NOT NULL CHECK (longitude >= -180.0 AND longitude <= 180.0),
    label       TEXT,
    accuracy_m  REAL CHECK (accuracy_m IS NULL OR accuracy_m >= 0),
    pinned_by   TEXT,
    pinned_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    source      TEXT,
    FOREIGN KEY(user_uid)  REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(case_id)   REFERENCES cases(case_id) ON DELETE SET NULL,
    FOREIGN KEY(pinned_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (user_uid IS NOT NULL OR case_id IS NOT NULL OR (label IS NOT NULL AND TRIM(label) <> ''))
);

CREATE INDEX IF NOT EXISTS idx_pin_user   ON gps_pins(user_uid);
CREATE INDEX IF NOT EXISTS idx_pin_case   ON gps_pins(case_id);
CREATE INDEX IF NOT EXISTS idx_pin_coords ON gps_pins(latitude, longitude);
CREATE INDEX IF NOT EXISTS idx_pin_by     ON gps_pins(pinned_by);

CREATE TABLE IF NOT EXISTS proximity_events (
    proximity_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_a         INTEGER NOT NULL CHECK (user_a > 0),
    shard_a        INTEGER CHECK (shard_a IS NULL OR (shard_a > 0)),
    user_b         INTEGER NOT NULL CHECK (user_b > 0),
    shard_b        INTEGER CHECK (shard_b IS NULL OR (shard_b > 0)),
    shared_pincode TEXT,
    distance_m     REAL CHECK (distance_m IS NULL OR distance_m >= 0),
    meeting_type   TEXT CHECK (meeting_type IS NULL OR meeting_type IN ('shared_address', 'shared_pincode', 'shared_contact', 'gps_overlap', 'other')),
    detected_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    severity       TEXT NOT NULL DEFAULT 'medium'
                   CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    source         TEXT,
    -- user_a lives in this shard; user_b may live in another shard.
    FOREIGN KEY(user_a) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    CHECK (
        (shard_a IS NOT NULL AND shard_b IS NOT NULL AND shard_a <> shard_b)
        OR user_a <> user_b
    )
);

CREATE INDEX IF NOT EXISTS idx_proximity_a ON proximity_events(user_a);
CREATE INDEX IF NOT EXISTS idx_proximity_b ON proximity_events(user_b);

CREATE TABLE IF NOT EXISTS field_reports (
    report_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id       INTEGER,
    agent_id      TEXT NOT NULL,
    title         TEXT NOT NULL,
    template_code TEXT DEFAULT 'generic',
    body          TEXT,
    location_text TEXT,
    media_refs    TEXT,                           -- JSON array of encrypted attachment paths
    status        TEXT NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'submitted', 'reviewed', 'archived')),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(case_id)  REFERENCES cases(case_id) ON DELETE SET NULL,
    FOREIGN KEY(agent_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_field_report_case  ON field_reports(case_id);
CREATE INDEX IF NOT EXISTS idx_field_report_agent ON field_reports(agent_id);

CREATE TRIGGER IF NOT EXISTS trg_field_reports_updated_at
AFTER UPDATE OF case_id, agent_id, title, template_code, body, location_text, media_refs, status ON field_reports
BEGIN
    UPDATE field_reports
       SET updated_at = CURRENT_TIMESTAMP
     WHERE report_id = new.report_id;
END;

-- ============================================================================
-- Review recommendation: field reports need a review decision, and location
-- evidence needs its own retention lifecycle under documented authority.
-- ============================================================================

CREATE TABLE IF NOT EXISTS field_report_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    report_id   INTEGER NOT NULL,
    reviewer_id TEXT NOT NULL,
    decision    TEXT NOT NULL
                CHECK (decision IN ('approved', 'changes_requested', 'rejected', 'escalated')),
    comments    TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(report_id)   REFERENCES field_reports(report_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewer_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_field_report_review_report ON field_report_reviews(report_id);
CREATE INDEX IF NOT EXISTS idx_field_report_review_result ON field_report_reviews(decision);
CREATE INDEX IF NOT EXISTS idx_field_report_review_by     ON field_report_reviews(reviewer_id);

CREATE TABLE IF NOT EXISTS location_data_retention (
    retention_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_id     INTEGER,
    resource_type TEXT NOT NULL
                  CHECK (resource_type IN ('geofence_hit', 'gps_pin', 'proximity_event')),
    resource_id   INTEGER,
    user_uid      INTEGER,
    expires_at    DATETIME,
    action        TEXT NOT NULL DEFAULT 'review'
                  CHECK (action IN ('review', 'anonymize', 'delete')),
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'processed', 'deferred', 'cancelled')),
    processed_at  DATETIME,
    FOREIGN KEY(policy_id) REFERENCES retention_policies(policy_id) ON DELETE SET NULL,
    FOREIGN KEY(user_uid)  REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_location_retention_user   ON location_data_retention(user_uid);
CREATE INDEX IF NOT EXISTS idx_location_retention_expiry ON location_data_retention(expires_at);
CREATE INDEX IF NOT EXISTS idx_location_retention_policy ON location_data_retention(policy_id);

-- ===== 18_team_tasks.sql =====
-- ============================================================================
-- 18_team_tasks.sql — Case tasks, P2P sync state
-- ============================================================================

CREATE TABLE IF NOT EXISTS case_tasks (
    task_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    case_id      INTEGER NOT NULL,
    title        TEXT NOT NULL,
    description  TEXT,
    assignee_id  TEXT,
    assigned_by  TEXT,
    status       TEXT NOT NULL DEFAULT 'open'
                 CHECK (status IN ('open', 'in_progress', 'done', 'blocked')),
    priority     TEXT NOT NULL DEFAULT 'medium'
                 CHECK (priority IN ('low', 'medium', 'high', 'critical')),
    due_at       DATETIME,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    completed_at DATETIME,
    FOREIGN KEY(case_id)     REFERENCES cases(case_id) ON DELETE CASCADE,
    FOREIGN KEY(assignee_id) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(assigned_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (completed_at IS NULL OR completed_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_task_case        ON case_tasks(case_id);
CREATE INDEX IF NOT EXISTS idx_task_assignee    ON case_tasks(assignee_id);
CREATE INDEX IF NOT EXISTS idx_task_assigned_by ON case_tasks(assigned_by);
CREATE INDEX IF NOT EXISTS idx_task_status      ON case_tasks(status);

CREATE TRIGGER IF NOT EXISTS trg_case_tasks_updated_at
AFTER UPDATE OF case_id, title, description, assignee_id, assigned_by, status, priority, due_at, completed_at ON case_tasks
BEGIN
    UPDATE case_tasks
       SET updated_at = CURRENT_TIMESTAMP
     WHERE task_id = new.task_id;
END;

CREATE TABLE IF NOT EXISTS p2p_sync_state (
    sync_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    peer_id       TEXT NOT NULL,
    device_id     TEXT,
    dataset       TEXT NOT NULL
                  CHECK (dataset IN ('cases', 'watchlist', 'search_logs', 'local_edits', 'all')),
    direction     TEXT NOT NULL DEFAULT 'both'
                  CHECK (direction IN ('push', 'pull', 'both')),
    last_sync_at  DATETIME,
    pending_edits INTEGER NOT NULL DEFAULT 0 CHECK (pending_edits >= 0),
    status        TEXT NOT NULL DEFAULT 'idle'
                  CHECK (status IN ('idle', 'syncing', 'error', 'offline')),
    last_error    TEXT,
    updated_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(peer_id, dataset)
);

CREATE INDEX IF NOT EXISTS idx_p2p_peer   ON p2p_sync_state(peer_id);
CREATE INDEX IF NOT EXISTS idx_p2p_status ON p2p_sync_state(status);

CREATE TRIGGER IF NOT EXISTS trg_p2p_sync_updated_at
AFTER UPDATE OF peer_id, device_id, dataset, direction, last_sync_at, pending_edits, status, last_error ON p2p_sync_state
BEGIN
    UPDATE p2p_sync_state
       SET updated_at = CURRENT_TIMESTAMP
     WHERE sync_id = new.sync_id;
END;

CREATE TABLE IF NOT EXISTS task_comments (
    comment_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    task_id     INTEGER NOT NULL,
    author_id   TEXT NOT NULL,
    body        TEXT NOT NULL,
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(task_id)   REFERENCES case_tasks(task_id) ON DELETE CASCADE,
    FOREIGN KEY(author_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_task_comment_task   ON task_comments(task_id);
CREATE INDEX IF NOT EXISTS idx_task_comment_author ON task_comments(author_id);

CREATE TABLE IF NOT EXISTS task_status_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    task_id     INTEGER NOT NULL,
    old_status  TEXT CHECK (old_status IS NULL OR old_status IN ('open', 'in_progress', 'done', 'blocked')),
    new_status  TEXT NOT NULL CHECK (new_status IN ('open', 'in_progress', 'done', 'blocked')),
    changed_by  TEXT NOT NULL,
    changed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(task_id)    REFERENCES case_tasks(task_id) ON DELETE CASCADE,
    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_task_hist_task ON task_status_history(task_id);
CREATE INDEX IF NOT EXISTS idx_task_hist_by   ON task_status_history(changed_by);

CREATE TABLE IF NOT EXISTS sync_conflicts (
    conflict_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    dataset             TEXT NOT NULL,
    record_key          TEXT NOT NULL,
    local_peer          TEXT,
    remote_peer         TEXT,
    local_hash          TEXT,
    remote_hash         TEXT,
    local_payload_json  TEXT,
    remote_payload_json TEXT,
    resolution          TEXT NOT NULL DEFAULT 'pending'
                        CHECK (resolution IN ('pending', 'keep_local', 'accept_remote', 'merged', 'ignored')),
    resolved_by         TEXT,
    detected_at         DATETIME DEFAULT CURRENT_TIMESTAMP,
    resolved_at         DATETIME,
    FOREIGN KEY(resolved_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE(dataset, record_key, local_peer, remote_peer)
);

CREATE INDEX IF NOT EXISTS idx_sync_conf_res ON sync_conflicts(resolution);
CREATE INDEX IF NOT EXISTS idx_sync_conf_by  ON sync_conflicts(resolved_by);

-- ===== 19_security_vault.sql =====
-- ============================================================================
-- 19_security_vault.sql — Tamper, vault timers, QR share, biometric keys
-- ============================================================================

CREATE TABLE IF NOT EXISTS tamper_events (
    event_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    incident_id  INTEGER,
    event_type   TEXT NOT NULL
                 CHECK (event_type IN ('screenshot', 'screen_record', 'root', 'debugger', 'usb', 'adb', 'frida', 'xposed', 'other')),
    detail       TEXT,
    severity     TEXT NOT NULL DEFAULT 'high'
                 CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    detected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    action_taken TEXT,
    device_id    TEXT,
    FOREIGN KEY(incident_id) REFERENCES security_incidents(incident_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_tamper_type     ON tamper_events(event_type);
CREATE INDEX IF NOT EXISTS idx_tamper_time     ON tamper_events(detected_at);
CREATE INDEX IF NOT EXISTS idx_tamper_incident ON tamper_events(incident_id);

CREATE TABLE IF NOT EXISTS vault_timers (
    timer_id                INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id                 TEXT NOT NULL,
    interval_days           INTEGER NOT NULL DEFAULT 30,
    armed_at                DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at              DATETIME,
    last_heartbeat_at       DATETIME,
    status                  TEXT NOT NULL DEFAULT 'armed' CHECK (status IN ('armed', 'warned', 'triggered', 'disarmed')),
    action                  TEXT NOT NULL DEFAULT 'wipe_local' CHECK (action IN ('wipe_local', 'lock_only', 'revoke_keys')),
    requires_confirmation   INTEGER NOT NULL DEFAULT 1 CHECK (requires_confirmation IN (0, 1)),
    confirmation_token_hash TEXT,
    recovery_policy         TEXT NOT NULL DEFAULT 'require_confirm'
                            CHECK (recovery_policy IN ('require_confirm', 'backup_first', 'admin_override')),
    grace_period_hours      INTEGER NOT NULL DEFAULT 24 CHECK (grace_period_hours >= 0),
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CHECK (interval_days > 0),
    CHECK (expires_at IS NULL OR expires_at >= armed_at)
);

CREATE INDEX IF NOT EXISTS idx_vault_user   ON vault_timers(user_id);
CREATE INDEX IF NOT EXISTS idx_vault_status ON vault_timers(status);
CREATE UNIQUE INDEX IF NOT EXISTS uq_vault_single_armed_per_user
    ON vault_timers(user_id) WHERE status = 'armed';

CREATE TABLE IF NOT EXISTS qr_share_audit (
    share_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    agent_id           TEXT NOT NULL,
    recipient_agent_id TEXT,
    target_type        TEXT NOT NULL CHECK (target_type IN ('record', 'case', 'graph')),
    target_id          TEXT NOT NULL,
    payload_hash       TEXT NOT NULL,
    created_at         DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at         DATETIME,
    revoked            INTEGER NOT NULL DEFAULT 0 CHECK (revoked IN (0, 1)),
    FOREIGN KEY(agent_id)           REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(recipient_agent_id) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (expires_at IS NULL OR expires_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_qr_agent     ON qr_share_audit(agent_id);
CREATE INDEX IF NOT EXISTS idx_qr_recipient ON qr_share_audit(recipient_agent_id);
CREATE INDEX IF NOT EXISTS idx_qr_target    ON qr_share_audit(target_type, target_id);

CREATE TABLE IF NOT EXISTS biometric_keys (
    key_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id        TEXT NOT NULL,
    key_alias      TEXT NOT NULL UNIQUE,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    invalidated_at DATETIME,
    status         TEXT NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active', 'invalidated', 'revoked')),
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_biometric_user ON biometric_keys(user_id);


CREATE TABLE IF NOT EXISTS key_rotation_history (
    rotation_id INTEGER PRIMARY KEY AUTOINCREMENT,
    key_alias   TEXT NOT NULL,
    rotated_by  TEXT NOT NULL,
    reason      TEXT,
    rotated_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(key_alias)  REFERENCES biometric_keys(key_alias) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY(rotated_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_key_rot_alias ON key_rotation_history(key_alias);
CREATE INDEX IF NOT EXISTS idx_key_rot_by    ON key_rotation_history(rotated_by);

CREATE TABLE IF NOT EXISTS security_incident_reviews (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    incident_id INTEGER NOT NULL,
    reviewed_by TEXT NOT NULL,
    verdict     TEXT NOT NULL CHECK (verdict IN ('confirmed', 'false_positive', 'mitigated')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(incident_id) REFERENCES security_incidents(incident_id) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_sec_rev_inc ON security_incident_reviews(incident_id);
CREATE INDEX IF NOT EXISTS idx_sec_rev_by  ON security_incident_reviews(reviewed_by);

-- ===== 20_map_geo.sql =====
-- ============================================================================
-- 20_map_geo.sql — Pincode lookup cache + migration trails
-- ============================================================================
-- `pincode_cache` stores responses from the opt-in India Post API. It never
-- replaces shard data; `source` records where each row came from.
-- ============================================================================

CREATE TABLE IF NOT EXISTS geo_data_sources (
    geo_source_id INTEGER PRIMARY KEY AUTOINCREMENT,
    source_code   TEXT NOT NULL UNIQUE,
    display_name  TEXT NOT NULL,
    source_type   TEXT NOT NULL DEFAULT 'postal_api'
                  CHECK (source_type IN ('postal_api', 'offline_dataset', 'manual', 'survey')),
    trust_score   REAL DEFAULT 0 CHECK (trust_score >= 0 AND trust_score <= 1),
    license_note  TEXT,
    active        INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO geo_data_sources(source_code, display_name, source_type, trust_score, license_note) VALUES
    ('postal_api',     'India Post PINCODE API', 'postal_api',     0.9, 'Public postal service'),
    ('offline_dataset','Bundled PINcode dataset','offline_dataset',0.7, 'Offline reference data'),
    ('manual',         'Operator verified',      'manual',         0.8, 'Documented field verification');

CREATE TABLE IF NOT EXISTS pincode_cache (
    pincode    TEXT PRIMARY KEY,
    district   TEXT,
    state      TEXT,
    country    TEXT DEFAULT 'India',
    latitude   REAL CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),
    longitude  REAL CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0)),
    source     TEXT NOT NULL DEFAULT 'postal_api', -- postal_api | offline_dataset | manual
    cached_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME,
    FOREIGN KEY(source) REFERENCES geo_data_sources(source_code) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]')
);

CREATE INDEX IF NOT EXISTS idx_pincode_state  ON pincode_cache(state);
CREATE INDEX IF NOT EXISTS idx_pincode_expiry ON pincode_cache(expires_at);
CREATE INDEX IF NOT EXISTS idx_pincode_source ON pincode_cache(source);

CREATE TABLE IF NOT EXISTS migration_trails (
    trail_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER NOT NULL,
    from_location TEXT,
    to_location   TEXT,
    from_circle   TEXT,
    to_circle     TEXT,
    from_pincode  TEXT CHECK (from_pincode IS NULL OR from_pincode = '' OR from_pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]'),
    to_pincode    TEXT CHECK (to_pincode IS NULL OR to_pincode = '' OR to_pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]'),
    moved_at      DATETIME,
    detected_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    source        TEXT,
    FOREIGN KEY(user_uid) REFERENCES indian_user_master(user_uid) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_migration_user ON migration_trails(user_uid);
CREATE INDEX IF NOT EXISTS idx_migration_time ON migration_trails(moved_at);

CREATE TABLE IF NOT EXISTS geo_cache_versions (
    version_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    source_code  TEXT NOT NULL,
    dataset_name TEXT NOT NULL,
    version_tag  TEXT NOT NULL,
    checksum     TEXT,
    row_count    INTEGER NOT NULL DEFAULT 0 CHECK (row_count >= 0),
    is_active    INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
    activated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(source_code) REFERENCES geo_data_sources(source_code) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE(source_code, dataset_name, version_tag)
);

CREATE INDEX IF NOT EXISTS idx_geo_version_source ON geo_cache_versions(source_code);
CREATE UNIQUE INDEX IF NOT EXISTS uq_geo_single_active_version
    ON geo_cache_versions(source_code, dataset_name) WHERE is_active = 1;

-- ===== 21_reports.sql =====
-- ============================================================================
-- 21_reports.sql — Generated reports and dashboard cache
-- ============================================================================

CREATE TABLE IF NOT EXISTS intel_reports (
    report_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    title        TEXT NOT NULL,
    report_type  TEXT NOT NULL DEFAULT 'dossier'
                 CHECK (report_type IN ('dossier', 'case', 'graph', 'comparison', 'summary', 'other')),
    generated_by TEXT,
    target_type  TEXT CHECK (target_type IS NULL OR target_type IN ('record', 'case', 'graph', 'batch')),
    target_id    TEXT,
    content_json TEXT CHECK (content_json IS NULL OR json_valid(content_json)),
    file_hash    TEXT,
    created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(generated_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_report_type         ON intel_reports(report_type);
CREATE INDEX IF NOT EXISTS idx_report_target       ON intel_reports(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_report_time         ON intel_reports(created_at);
CREATE INDEX IF NOT EXISTS idx_report_generated_by ON intel_reports(generated_by);

CREATE TABLE IF NOT EXISTS dashboard_cache (
    cache_key    TEXT PRIMARY KEY,
    payload_json TEXT NOT NULL CHECK (json_valid(payload_json)),
    source       TEXT,
    computed_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    expires_at   DATETIME
);

CREATE INDEX IF NOT EXISTS idx_dashboard_time   ON dashboard_cache(computed_at);
CREATE INDEX IF NOT EXISTS idx_dashboard_expiry ON dashboard_cache(expires_at);

-- ============================================================================
-- Review recommendation: a report is immutable per version, each access is
-- audited, and dashboard layout is an explicit per-user preference.
-- ============================================================================

CREATE TABLE IF NOT EXISTS report_versions (
    version_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    report_id      INTEGER NOT NULL,
    version_no     INTEGER NOT NULL CHECK (version_no > 0),
    content_hash   TEXT NOT NULL,
    content_json   TEXT CHECK (content_json IS NULL OR json_valid(content_json)),
    change_summary TEXT,
    created_by     TEXT,
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(report_id)  REFERENCES intel_reports(report_id) ON DELETE RESTRICT,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE(report_id, version_no)
);

CREATE INDEX IF NOT EXISTS idx_report_version_report ON report_versions(report_id);
CREATE INDEX IF NOT EXISTS idx_report_version_by     ON report_versions(created_by);

CREATE TRIGGER IF NOT EXISTS trg_report_versions_no_update
BEFORE UPDATE ON report_versions
BEGIN
    SELECT RAISE(ABORT, 'report_versions entries are immutable');
END;

CREATE TRIGGER IF NOT EXISTS trg_report_versions_no_delete
BEFORE DELETE ON report_versions
BEGIN
    SELECT RAISE(ABORT, 'report_versions entries are immutable');
END;

CREATE TABLE IF NOT EXISTS report_access_audit (
    access_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    report_id   INTEGER NOT NULL,
    actor_id    TEXT NOT NULL,
    action      TEXT NOT NULL
                CHECK (action IN ('view', 'download', 'share', 'delete')),
    decision    TEXT NOT NULL CHECK (decision IN ('allow', 'deny')),
    reason      TEXT,
    accessed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(report_id) REFERENCES intel_reports(report_id) ON DELETE RESTRICT,
    FOREIGN KEY(actor_id)  REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_report_access_report ON report_access_audit(report_id);
CREATE INDEX IF NOT EXISTS idx_report_access_actor  ON report_access_audit(actor_id);

CREATE TRIGGER IF NOT EXISTS trg_report_access_no_update
BEFORE UPDATE ON report_access_audit
BEGIN
    SELECT RAISE(ABORT, 'report_access_audit is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_report_access_no_delete
BEFORE DELETE ON report_access_audit
BEGIN
    SELECT RAISE(ABORT, 'report_access_audit is immutable and append-only');
END;

CREATE TABLE IF NOT EXISTS dashboard_preferences (
    preference_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id         TEXT NOT NULL UNIQUE,
    dashboard_code  TEXT NOT NULL DEFAULT 'default',
    layout_json     TEXT CHECK (layout_json IS NULL OR json_valid(layout_json)),
    refresh_seconds INTEGER NOT NULL DEFAULT 300 CHECK (refresh_seconds > 0),
    theme           TEXT NOT NULL DEFAULT 'tactical',
    updated_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TRIGGER IF NOT EXISTS trg_dashboard_prefs_updated_at
AFTER UPDATE OF user_id, dashboard_code, layout_json, refresh_seconds, theme ON dashboard_preferences
BEGIN
    UPDATE dashboard_preferences
       SET updated_at = CURRENT_TIMESTAMP
     WHERE preference_id = new.preference_id;
END;

-- ===== 22_privacy_compliance.sql =====
-- ============================================================================
-- 22_privacy_compliance.sql — P0 Privacy, retention & DPDP consent lifecycle
-- ============================================================================

CREATE TABLE IF NOT EXISTS retention_policies (
    policy_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_code    TEXT NOT NULL UNIQUE,
    data_category  TEXT NOT NULL
                   CHECK (data_category IN ('master_record', 'cdr', 'financial', 'geo', 'online_cache', 'comms', 'social', 'body', 'audit', 'other')),
    retention_days INTEGER NOT NULL CHECK (retention_days > 0),
    auto_action    TEXT NOT NULL DEFAULT 'review'
                   CHECK (auto_action IN ('archive', 'anonymize', 'delete', 'review')),
    legal_basis    TEXT,
    is_active      INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at     DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_retention_category ON retention_policies(data_category);

INSERT OR IGNORE INTO retention_policies(policy_code, data_category, retention_days, auto_action, legal_basis) VALUES
    ('online_cache_default', 'online_cache', 30,  'delete',    'Operational freshness'),
    ('geo_pins_standard',    'geo',          365, 'review',    'Lawful investigation retention'),
    ('master_standard',      'master_record',1825,'review',    'Statutory case archive');

CREATE TABLE IF NOT EXISTS deletion_requests (
    deletion_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER NOT NULL,
    requested_by  TEXT NOT NULL,
    reason        TEXT,
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'approved', 'in_progress', 'completed', 'rejected')),
    verified_by   TEXT,
    verified_at   DATETIME,
    executed_at   DATETIME,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(requested_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(verified_by)  REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (verified_at IS NULL OR verified_at >= created_at),
    CHECK (executed_at IS NULL OR verified_at IS NULL OR executed_at >= verified_at)
);

CREATE INDEX IF NOT EXISTS idx_deletion_uid    ON deletion_requests(user_uid);
CREATE INDEX IF NOT EXISTS idx_deletion_status ON deletion_requests(status);
CREATE INDEX IF NOT EXISTS idx_deletion_req_by ON deletion_requests(requested_by);
CREATE INDEX IF NOT EXISTS idx_deletion_ver_by ON deletion_requests(verified_by);

CREATE TABLE IF NOT EXISTS data_access_requests (
    request_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid      INTEGER,
    request_type  TEXT NOT NULL
                  CHECK (request_type IN ('export', 'rectification', 'erasure', 'restriction', 'access')),
    requester_ref TEXT NOT NULL,
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'verified', 'fulfilled', 'rejected')),
    fulfilled_by  TEXT,
    fulfilled_at  DATETIME,
    notes         TEXT,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)     REFERENCES indian_user_master(user_uid) ON DELETE SET NULL,
    FOREIGN KEY(fulfilled_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (fulfilled_at IS NULL OR fulfilled_at >= created_at)
);

CREATE INDEX IF NOT EXISTS idx_dar_uid    ON data_access_requests(user_uid);
CREATE INDEX IF NOT EXISTS idx_dar_status ON data_access_requests(status);
CREATE INDEX IF NOT EXISTS idx_dar_by     ON data_access_requests(fulfilled_by);

CREATE TABLE IF NOT EXISTS processing_purposes (
    purpose_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    purpose_code  TEXT NOT NULL UNIQUE,
    title         TEXT NOT NULL,
    lawful_basis  TEXT NOT NULL,
    description   TEXT,
    active        INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO processing_purposes(purpose_code, title, lawful_basis, description) VALUES
    ('lawful_inquiry', 'Authorized Investigation', 'statutory_duty', 'Case-linked identity & entity correlation'),
    ('data_quality',   'Record Deduplication',     'legitimate_interest', 'Maintaining accuracy across shards');

CREATE TABLE IF NOT EXISTS consent_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    consent_id  INTEGER NOT NULL,
    user_uid    INTEGER NOT NULL,
    action      TEXT NOT NULL
                CHECK (action IN ('granted', 'withdrawn', 'renewed', 'expired', 'deletion_requested')),
    actor       TEXT,
    reason      TEXT,
    recorded_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(consent_id) REFERENCES consent_records(consent_id) ON DELETE CASCADE,
    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(actor)      REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_consent_hist_uid   ON consent_history(user_uid);
CREATE INDEX IF NOT EXISTS idx_consent_hist_cid   ON consent_history(consent_id);
CREATE INDEX IF NOT EXISTS idx_consent_hist_actor ON consent_history(actor);

-- ===== 23_evidence_chain.sql =====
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

-- ===== 24_access_control.sql =====
-- ============================================================================
-- 24_access_control.sql — P0 Normalized RBAC, policies & permission audit
--
-- REFERENCE SCHEMA ONLY: the Flutter client does not enforce these tables at
-- runtime. They are exposed through manual schema-extension CRUD, access to
-- local data is gated only by the app lock (single-operator model), and the
-- natively exported `fbi_check_user_role` returns unavailable. Do not represent
-- this schema as an authorization boundary.
-- ============================================================================

CREATE TABLE IF NOT EXISTS role_permissions (
    perm_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    role_name     TEXT NOT NULL CHECK (role_name IN ('Admin', 'Analyst', 'Viewer')),
    resource_name TEXT NOT NULL,
    action_name   TEXT NOT NULL CHECK (action_name IN ('read', 'write', 'export', 'delete', 'admin')),
    allowed       INTEGER NOT NULL DEFAULT 1 CHECK (allowed IN (0, 1)),
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(role_name, resource_name, action_name)
);

CREATE INDEX IF NOT EXISTS idx_role_perm_role ON role_permissions(role_name);

INSERT OR IGNORE INTO role_permissions(role_name, resource_name, action_name, allowed) VALUES
    ('Admin',   'master_records',    'read',   1),
    ('Admin',   'master_records',    'write',  1),
    ('Admin',   'master_records',    'export', 1),
    ('Admin',   'master_records',    'delete', 1),
    ('Admin',   'vault_timers',      'admin',  1),
    ('Admin',   'evidence_chain',    'read',   1),
    ('Admin',   'evidence_chain',    'write',  1),
    ('Admin',   'privacy_compliance','admin',  1),
    ('Admin',   'backup_history',    'admin',  1),
    ('Analyst', 'master_records',    'read',   1),
    ('Analyst', 'master_records',    'write',  1),
    ('Analyst', 'master_records',    'export', 1),
    ('Analyst', 'cases',             'write',  1),
    ('Analyst', 'evidence_chain',    'read',   1),
    ('Analyst', 'evidence_chain',    'write',  1),
    ('Analyst', 'cdr_records',       'read',   1),
    ('Analyst', 'financial',         'read',   1),
    ('Analyst', 'body_profiles',     'read',   1),
    ('Viewer',  'master_records',    'read',   1),
    ('Viewer',  'cases',             'read',   1);

CREATE TABLE IF NOT EXISTS user_permission_overrides (
    override_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id       TEXT NOT NULL,
    resource_name TEXT NOT NULL,
    action_name   TEXT NOT NULL CHECK (action_name IN ('read', 'write', 'export', 'delete', 'admin')),
    allowed       INTEGER NOT NULL CHECK (allowed IN (0, 1)),
    granted_by    TEXT NOT NULL,
    reason        TEXT,
    expires_at    DATETIME,
    created_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id)    REFERENCES user_roles(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY(granted_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE(user_id, resource_name, action_name)
);

CREATE INDEX IF NOT EXISTS idx_user_override_uid ON user_permission_overrides(user_id);
CREATE INDEX IF NOT EXISTS idx_user_override_exp ON user_permission_overrides(expires_at);
CREATE INDEX IF NOT EXISTS idx_user_override_by  ON user_permission_overrides(granted_by);

CREATE TABLE IF NOT EXISTS access_policies (
    policy_id                INTEGER PRIMARY KEY AUTOINCREMENT,
    policy_code              TEXT NOT NULL UNIQUE,
    resource_name            TEXT NOT NULL,
    min_role                 TEXT NOT NULL CHECK (min_role IN ('Admin', 'Analyst', 'Viewer')),
    requires_mfa             INTEGER NOT NULL DEFAULT 0 CHECK (requires_mfa IN (0, 1)),
    requires_case_assignment INTEGER NOT NULL DEFAULT 0 CHECK (requires_case_assignment IN (0, 1)),
    description              TEXT,
    active                   INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at               DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO access_policies(policy_code, resource_name, min_role, requires_mfa, requires_case_assignment, description) VALUES
    ('pii_full_dossier', 'master_profile_360',       'Analyst', 1, 0, 'Full unmasked dossier access'),
    ('pii_restricted',   'master_profile_restricted','Viewer',  0, 0, 'Minimum-field masked profile view'),
    ('vault_wipe_ctrl',  'vault_timers',             'Admin',   1, 0, 'Confirm or disarm wipe timers');

CREATE TABLE IF NOT EXISTS permission_audit (
    audit_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id       TEXT NOT NULL,
    resource_name TEXT NOT NULL,
    action_name   TEXT NOT NULL,
    decision      TEXT NOT NULL CHECK (decision IN ('allow', 'deny')),
    reason        TEXT,
    evaluated_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_id) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_perm_audit_uid  ON permission_audit(user_id);
CREATE INDEX IF NOT EXISTS idx_perm_audit_res  ON permission_audit(resource_name, action_name);
CREATE INDEX IF NOT EXISTS idx_perm_audit_time ON permission_audit(evaluated_at);

CREATE TRIGGER IF NOT EXISTS trg_perm_audit_no_update
BEFORE UPDATE ON permission_audit
BEGIN
    SELECT RAISE(ABORT, 'permission_audit is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_perm_audit_no_delete
BEFORE DELETE ON permission_audit
BEGIN
    SELECT RAISE(ABORT, 'permission_audit is immutable and append-only');
END;

-- ===== 25_data_quality.sql =====
-- ============================================================================
-- 25_data_quality.sql — P1 Data validation rules, runs, issues & reviews
-- ============================================================================

CREATE TABLE IF NOT EXISTS validation_rules (
    rule_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    rule_code       TEXT NOT NULL UNIQUE,
    table_name      TEXT NOT NULL DEFAULT 'indian_user_master',
    field_name      TEXT NOT NULL,
    rule_type       TEXT NOT NULL
                    CHECK (rule_type IN ('regex', 'range', 'referential', 'consistency', 'completeness')),
    pattern_or_expr TEXT NOT NULL,
    severity        TEXT NOT NULL DEFAULT 'medium'
                    CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    description     TEXT,
    active          INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO validation_rules(rule_code, table_name, field_name, rule_type, pattern_or_expr, severity, description) VALUES
    ('mobile_in_10', 'indian_user_master', 'primary_mobile', 'regex', '^(?:\+91[\s-]?|91[\s-]?|0)?[6-9]\d{9}$', 'high',   'Indian 10-digit mobile format'),
    ('pan_format',   'indian_user_master', 'pan_number',     'regex', '^[A-Za-z]{5}\d{4}[A-Za-z]$',             'high',   'PAN 10-char format'),
    ('pincode_in_6', 'indian_user_master', 'pincode',        'regex', '^[1-9]\d{5}$',                           'medium', '6-digit Indian PIN code'),
    ('ifsc_format',  'indian_user_master', 'ifsc_code',      'regex', '^[A-Za-z]{4}0[A-Za-z0-9]{6}$',           'medium', 'RBI 11-char IFSC format'),
    ('aadhaar_12',   'indian_user_master', 'aadhaar_id',     'regex', '^[1-9]\d{3}(?:[ -]?\d{4}){2}$',          'high',   '12-digit Aadhaar format'),
    ('gstin_15',     'indian_user_master', 'gstin_number',   'regex', '^\d{2}[A-Za-z]{5}\d{4}[A-Za-z][A-Za-z0-9]Z[A-Za-z0-9]$', 'medium', '15-char GSTIN format'),
    ('voter_epic',   'indian_user_master', 'voter_epic_no',  'regex', '^(?:[A-Za-z]{3}\d{7}|[A-Za-z0-9]{10})$', 'medium', 'Voter EPIC format'),
    ('dob_iso',      'indian_user_master', 'dob',            'regex', '^\d{4}-\d{2}-\d{2}$',                    'low',    'ISO YYYY-MM-DD birth date'),
    ('upi_format',   'indian_user_master', 'upi_handles',    'regex', '^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+$',       'medium', 'UPI VPA handle format');

CREATE TABLE IF NOT EXISTS validation_runs (
    run_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    scope         TEXT NOT NULL DEFAULT 'all_shards',
    total_checked INTEGER NOT NULL DEFAULT 0 CHECK (total_checked >= 0),
    issues_found  INTEGER NOT NULL DEFAULT 0 CHECK (issues_found >= 0),
    triggered_by  TEXT,
    status        TEXT NOT NULL DEFAULT 'running'
                  CHECK (status IN ('running', 'completed', 'failed')),
    started_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    finished_at   DATETIME,
    FOREIGN KEY(triggered_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (finished_at IS NULL OR finished_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_val_run_status ON validation_runs(status);
CREATE INDEX IF NOT EXISTS idx_val_run_by     ON validation_runs(triggered_by);

CREATE TABLE IF NOT EXISTS data_quality_issues (
    issue_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    run_id       INTEGER,
    user_uid     INTEGER NOT NULL,
    rule_id      INTEGER,
    table_name   TEXT NOT NULL DEFAULT 'indian_user_master',
    field_name   TEXT NOT NULL,
    severity     TEXT NOT NULL DEFAULT 'medium'
                 CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    issue_detail TEXT NOT NULL,
    status       TEXT NOT NULL DEFAULT 'open'
                 CHECK (status IN ('open', 'resolved', 'ignored')),
    resolved_by  TEXT,
    resolved_at  DATETIME,
    detected_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(run_id)      REFERENCES validation_runs(run_id) ON DELETE SET NULL,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(rule_id)     REFERENCES validation_rules(rule_id) ON DELETE SET NULL,
    FOREIGN KEY(resolved_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_dq_run         ON data_quality_issues(run_id);
CREATE INDEX IF NOT EXISTS idx_dq_rule        ON data_quality_issues(rule_id);
CREATE INDEX IF NOT EXISTS idx_dq_uid         ON data_quality_issues(user_uid);
CREATE INDEX IF NOT EXISTS idx_dq_status      ON data_quality_issues(status);
CREATE INDEX IF NOT EXISTS idx_dq_severity    ON data_quality_issues(severity);
CREATE INDEX IF NOT EXISTS idx_dq_resolved_by ON data_quality_issues(resolved_by);

CREATE TABLE IF NOT EXISTS record_review_history (
    review_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid    INTEGER NOT NULL,
    reviewed_by TEXT NOT NULL,
    outcome     TEXT NOT NULL
                CHECK (outcome IN ('verified', 'flagged', 'corrected', 'rejected')),
    notes       TEXT,
    reviewed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(reviewed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_rec_review_uid ON record_review_history(user_uid);
CREATE INDEX IF NOT EXISTS idx_rec_review_by  ON record_review_history(reviewed_by);

CREATE VIEW IF NOT EXISTS data_quality_summary_view AS
SELECT
    severity,
    status,
    COUNT(*) AS issue_count
FROM data_quality_issues
GROUP BY severity, status;

-- ===== 26_import_pipeline.sql =====
-- ============================================================================
-- 26_import_pipeline.sql — P1 Batch ingestion provenance & error tracking
-- ============================================================================

CREATE TABLE IF NOT EXISTS import_batches (
    batch_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_name    TEXT NOT NULL,
    source_code   TEXT,
    imported_by   TEXT NOT NULL,
    total_files   INTEGER NOT NULL DEFAULT 0 CHECK (total_files >= 0),
    total_rows    INTEGER NOT NULL DEFAULT 0 CHECK (total_rows >= 0),
    accepted_rows INTEGER NOT NULL DEFAULT 0 CHECK (accepted_rows >= 0),
    rejected_rows INTEGER NOT NULL DEFAULT 0 CHECK (rejected_rows >= 0),
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending', 'validating', 'importing', 'completed', 'failed', 'rolled_back')),
    started_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    finished_at   DATETIME,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(imported_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CHECK (accepted_rows + rejected_rows <= total_rows),
    CHECK (finished_at IS NULL OR finished_at >= started_at)
);

CREATE INDEX IF NOT EXISTS idx_import_batch_status ON import_batches(status);
CREATE INDEX IF NOT EXISTS idx_import_batch_source ON import_batches(source_code);
CREATE INDEX IF NOT EXISTS idx_import_batch_by     ON import_batches(imported_by);

CREATE TABLE IF NOT EXISTS import_files (
    file_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id    INTEGER NOT NULL,
    file_name   TEXT NOT NULL,
    file_format TEXT NOT NULL CHECK (file_format IN ('csv', 'json', 'sqlite', 'vcf', 'xlsx', 'pdf', 'parquet', 'xml')),
    sha256_hash TEXT NOT NULL,
    size_bytes  INTEGER CHECK (size_bytes IS NULL OR size_bytes >= 0),
    row_count   INTEGER DEFAULT 0 CHECK (row_count >= 0),
    status      TEXT NOT NULL DEFAULT 'queued'
                CHECK (status IN ('queued', 'validated', 'imported', 'failed')),
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id) REFERENCES import_batches(batch_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_import_file_batch ON import_files(batch_id);
CREATE INDEX IF NOT EXISTS idx_import_file_hash  ON import_files(sha256_hash);

CREATE TABLE IF NOT EXISTS import_validation_errors (
    error_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id         INTEGER NOT NULL,
    file_id          INTEGER,
    row_number       INTEGER CHECK (row_number IS NULL OR row_number >= 0),
    field_name       TEXT,
    raw_value_masked TEXT,
    error_message    TEXT NOT NULL,
    severity         TEXT NOT NULL DEFAULT 'error'
                     CHECK (severity IN ('warning', 'error')),
    created_at       DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id) REFERENCES import_batches(batch_id) ON DELETE CASCADE,
    FOREIGN KEY(file_id)  REFERENCES import_files(file_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_import_err_batch ON import_validation_errors(batch_id);
CREATE INDEX IF NOT EXISTS idx_import_err_file  ON import_validation_errors(file_id);

CREATE TABLE IF NOT EXISTS import_processing_history (
    history_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    batch_id    INTEGER NOT NULL,
    stage       TEXT NOT NULL
                CHECK (stage IN ('queued', 'hashing', 'validating', 'staging', 'importing', 'indexing', 'completed', 'failed', 'rolled_back')),
    status      TEXT NOT NULL
                CHECK (status IN ('started', 'ok', 'warning', 'error', 'skipped')),
    message     TEXT,
    recorded_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(batch_id) REFERENCES import_batches(batch_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_import_hist_batch ON import_processing_history(batch_id);

-- ===== 27_backup_recovery.sql =====
-- ============================================================================
-- 27_backup_recovery.sql — P1 Backup, restore, DB health & integrity logs
-- ============================================================================

CREATE TABLE IF NOT EXISTS backup_history (
    backup_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    backup_path TEXT NOT NULL UNIQUE,
    backup_type TEXT NOT NULL DEFAULT 'full'
                CHECK (backup_type IN ('full', 'incremental', 'shard_snapshot', 'local_vault')),
    sha256_hash TEXT NOT NULL
                CHECK (length(trim(sha256_hash)) >= 4 AND sha256_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    size_bytes  INTEGER DEFAULT 0 CHECK (size_bytes >= 0),
    encrypted   INTEGER NOT NULL DEFAULT 1 CHECK (encrypted IN (0, 1)),
    key_alias   TEXT,
    created_by  TEXT NOT NULL,
    status      TEXT NOT NULL DEFAULT 'completed'
                CHECK (status IN ('in_progress', 'completed', 'verified', 'failed')),
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(key_alias)  REFERENCES biometric_keys(key_alias) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(created_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_backup_status ON backup_history(status);
CREATE INDEX IF NOT EXISTS idx_backup_key    ON backup_history(key_alias);
CREATE INDEX IF NOT EXISTS idx_backup_by     ON backup_history(created_by);

CREATE TABLE IF NOT EXISTS restore_history (
    restore_id              INTEGER PRIMARY KEY AUTOINCREMENT,
    backup_id               INTEGER NOT NULL,
    target_path             TEXT NOT NULL,
    restored_by             TEXT NOT NULL,
    verified_before_restore INTEGER NOT NULL DEFAULT 1 CHECK (verified_before_restore IN (0, 1)),
    status                  TEXT NOT NULL DEFAULT 'completed'
                            CHECK (status IN ('in_progress', 'completed', 'rolled_back', 'failed')),
    restored_at             DATETIME DEFAULT CURRENT_TIMESTAMP,
    notes                   TEXT,
    FOREIGN KEY(backup_id)   REFERENCES backup_history(backup_id) ON DELETE RESTRICT,
    FOREIGN KEY(restored_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_restore_backup ON restore_history(backup_id);
CREATE INDEX IF NOT EXISTS idx_restore_by     ON restore_history(restored_by);

CREATE TABLE IF NOT EXISTS database_health_checks (
    check_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    shard_id       INTEGER,
    target_name    TEXT NOT NULL,
    wal_pages      INTEGER DEFAULT 0 CHECK (wal_pages >= 0),
    freelist_count INTEGER DEFAULT 0 CHECK (freelist_count >= 0),
    page_size      INTEGER DEFAULT 65536 CHECK (page_size > 0),
    fts_rows       INTEGER DEFAULT 0 CHECK (fts_rows >= 0),
    master_rows    INTEGER DEFAULT 0 CHECK (master_rows >= 0),
    duration_ms    INTEGER DEFAULT 0 CHECK (duration_ms >= 0),
    checked_by     TEXT,
    status         TEXT NOT NULL DEFAULT 'healthy'
                   CHECK (status IN ('healthy', 'warning', 'critical')),
    checked_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(shard_id)   REFERENCES sync_state(shard_id) ON DELETE SET NULL,
    FOREIGN KEY(checked_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (shard_id IS NULL OR (shard_id > 0))
);

CREATE INDEX IF NOT EXISTS idx_db_health_target ON database_health_checks(target_name);
CREATE INDEX IF NOT EXISTS idx_db_health_shard  ON database_health_checks(shard_id);
CREATE INDEX IF NOT EXISTS idx_db_health_by     ON database_health_checks(checked_by);

CREATE TABLE IF NOT EXISTS integrity_check_history (
    integrity_id INTEGER PRIMARY KEY AUTOINCREMENT,
    shard_id     INTEGER,
    check_type   TEXT NOT NULL
                 CHECK (check_type IN ('quick_check', 'integrity_check', 'foreign_key_check', 'fts_rebuild')),
    passed       INTEGER NOT NULL CHECK (passed IN (0, 1)),
    duration_ms  INTEGER DEFAULT 0 CHECK (duration_ms >= 0),
    checked_by   TEXT,
    detail       TEXT,
    checked_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(shard_id)   REFERENCES sync_state(shard_id) ON DELETE SET NULL,
    FOREIGN KEY(checked_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    CHECK (shard_id IS NULL OR (shard_id > 0))
);

CREATE INDEX IF NOT EXISTS idx_integrity_shard ON integrity_check_history(shard_id);
CREATE INDEX IF NOT EXISTS idx_integrity_by    ON integrity_check_history(checked_by);

-- ===== 28_online_cache.sql =====
-- ============================================================================
-- 28_online_cache.sql — Unified cache for opt-in online OSINT & enrichment
-- ============================================================================
-- Every cached response retains its explicit `source` label and `expires_at`
-- timestamp. Online enrichment never auto-overwrites offline shard records.
-- Flutter client storage note: before SQLite write, `cache_key` is replaced by
-- a keyed HMAC lookup token and `query_value` / `payload_json` are replaced by
-- AES-256-CBC + HMAC-SHA256 JSON envelopes (the envelope is valid JSON, so the
-- `json_valid(payload_json)` check still holds). Keys stay in Keystore/Keychain.
-- ============================================================================

CREATE TABLE IF NOT EXISTS online_enrichment_cache (
    cache_key        TEXT PRIMARY KEY,
    provider_id      TEXT NOT NULL,
    query_value      TEXT NOT NULL,
    payload_json     TEXT NOT NULL CHECK (json_valid(payload_json)),
    source           TEXT NOT NULL,
    status_code      INTEGER,
    hit_count        INTEGER NOT NULL DEFAULT 0 CHECK (hit_count >= 0),
    cached_at        DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_accessed_at DATETIME,
    expires_at       DATETIME
);

CREATE INDEX IF NOT EXISTS idx_online_cache_provider ON online_enrichment_cache(provider_id);
CREATE INDEX IF NOT EXISTS idx_online_cache_expiry   ON online_enrichment_cache(expires_at);
CREATE INDEX IF NOT EXISTS idx_online_cache_lookup   ON online_enrichment_cache(provider_id, query_value, expires_at);

-- ===== 29_body_profile.sql =====
-- ============================================================================
-- 29_body_profile.sql — Physical / body intelligence
-- ============================================================================
-- Height, weight, blood group, body marks, disability (including the affected
-- body part), medical conditions, vision/dental, photos and change history.
--
-- Loaded last (after 28_*) because it references indian_user_master (01),
-- user_roles (06), attachments (07) and data_sources (10), all of which already exist.
--
-- Truth rule: every row must come from a documented, authorised source.
-- The app never invents a height, blood group, mark or disability.
-- ============================================================================

-- Controlled body-part vocabulary -------------------------------------------
-- "कौन सा हिस्सा" (which part) is answered with part_code, never free text
-- alone. Custom parts can be added with is_custom = 1; seeds stay fixed.
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS body_part_catalog (
    part_code   TEXT PRIMARY KEY,
    label_hi    TEXT,
    label_en    TEXT NOT NULL,
    region      TEXT NOT NULL DEFAULT 'other'
                CHECK (region IN ('head', 'neck', 'torso', 'upper_limb', 'lower_limb', 'other')),
    parent_code TEXT,
    is_custom   INTEGER NOT NULL DEFAULT 0 CHECK (is_custom IN (0, 1)),
    FOREIGN KEY(parent_code) REFERENCES body_part_catalog(part_code) ON DELETE SET NULL ON UPDATE CASCADE
);

INSERT OR IGNORE INTO body_part_catalog(part_code, label_hi, label_en, region, parent_code, is_custom) VALUES
    ('head',           'सिर',              'Head',           'head',       NULL,        0),
    ('face',           'चेहरा',            'Face',           'head',       'head',      0),
    ('forehead',       'माथा',             'Forehead',       'head',       'face',      0),
    ('left_eye',       'बाँया आँख',        'Left eye',       'head',       'face',      0),
    ('right_eye',      'दाँया आँख',        'Right eye',      'head',       'face',      0),
    ('left_ear',       'बाँया कान',        'Left ear',       'head',       'head',      0),
    ('right_ear',      'दाँया कान',        'Right ear',      'head',       'head',      0),
    ('nose',           'नाक',              'Nose',           'head',       'face',      0),
    ('chin',           'ठोड़ी',            'Chin',           'head',       'face',      0),
    ('neck',           'गर्दन',            'Neck',           'neck',       NULL,        0),
    ('chest',          'छाती',             'Chest',          'torso',      NULL,        0),
    ('abdomen',        'पेट',              'Abdomen',        'torso',      NULL,        0),
    ('back',           'पीठ',              'Back',           'torso',      NULL,        0),
    ('left_shoulder',  'बाँया कंधा',       'Left shoulder',  'upper_limb', NULL,        0),
    ('right_shoulder', 'दाँया कंधा',       'Right shoulder', 'upper_limb', NULL,        0),
    ('left_arm',       'बाँया हाथ',        'Left arm',       'upper_limb', 'left_shoulder', 0),
    ('right_arm',      'दाँया हाथ',        'Right arm',      'upper_limb', 'right_shoulder', 0),
    ('left_wrist',     'बाँयी कलाई',       'Left wrist',     'upper_limb', 'left_arm',  0),
    ('right_wrist',    'दाँयी कलाई',       'Right wrist',    'upper_limb', 'right_arm', 0),
    ('left_hand',      'बाँया हथेली',      'Left hand',      'upper_limb', 'left_wrist', 0),
    ('right_hand',     'दाँया हथेली',      'Right hand',     'upper_limb', 'right_wrist', 0),
    ('left_leg',       'बाँया पैर',        'Left leg',       'lower_limb', NULL,        0),
    ('right_leg',      'दाँया पैर',        'Right leg',      'lower_limb', NULL,        0),
    ('left_ankle',     'बाँया टखना',       'Left ankle',     'lower_limb', 'left_leg',  0),
    ('right_ankle',    'दाँया टखना',       'Right ankle',    'lower_limb', 'right_leg', 0),
    ('left_foot',      'बाँया पैर (तलवा)', 'Left foot',      'lower_limb', 'left_ankle', 0),
    ('right_foot',     'दाँया पैर (तलवा)', 'Right foot',     'lower_limb', 'right_ankle', 0);

CREATE INDEX IF NOT EXISTS idx_body_part_region ON body_part_catalog(region);
CREATE INDEX IF NOT EXISTS idx_body_part_parent ON body_part_catalog(parent_code);

-- One verified physical profile per person ----------------------------------

CREATE TABLE IF NOT EXISTS body_profiles (
    profile_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid    INTEGER NOT NULL UNIQUE,
    height_cm   REAL CHECK (height_cm IS NULL OR (height_cm > 0 AND height_cm < 300)),
    weight_kg   REAL CHECK (weight_kg IS NULL OR (weight_kg > 0 AND weight_kg < 500)),
    blood_group TEXT NOT NULL DEFAULT 'unknown'
                CHECK (blood_group IN ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-', 'unknown')),
    body_frame  TEXT NOT NULL DEFAULT 'unknown'
                CHECK (body_frame IN ('slim', 'medium', 'heavy', 'unknown')),
    complexion  TEXT,
    eye_color   TEXT,
    hair_color  TEXT,
    handedness  TEXT NOT NULL DEFAULT 'unknown'
                CHECK (handedness IN ('left', 'right', 'both', 'unknown')),
    posture     TEXT,
    gait        TEXT,
    source_code TEXT,
    verified    INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
    notes       TEXT,
    measured_at DATETIME,
    updated_by  TEXT,
    updated_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(updated_by)  REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_body_profile_blood  ON body_profiles(blood_group);
CREATE INDEX IF NOT EXISTS idx_body_profile_height ON body_profiles(height_cm);
CREATE INDEX IF NOT EXISTS idx_body_profile_source ON body_profiles(source_code);
CREATE INDEX IF NOT EXISTS idx_body_profile_by     ON body_profiles(updated_by);

CREATE TRIGGER IF NOT EXISTS trg_body_profiles_updated_at
AFTER UPDATE OF height_cm, weight_kg, blood_group, body_frame, complexion, eye_color,
    hair_color, handedness, posture, gait, source_code, verified, notes, measured_at, updated_by ON body_profiles
BEGIN
    UPDATE body_profiles
       SET updated_at = CURRENT_TIMESTAMP
     WHERE profile_id = new.profile_id;
END;

-- Re-measurable body dimensions ----------------------------------------------

CREATE TABLE IF NOT EXISTS body_measurements (
    measurement_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid       INTEGER NOT NULL,
    chest_cm       REAL CHECK (chest_cm IS NULL OR (chest_cm > 0 AND chest_cm < 300)),
    waist_cm       REAL CHECK (waist_cm IS NULL OR (waist_cm > 0 AND waist_cm < 300)),
    hip_cm         REAL CHECK (hip_cm IS NULL OR (hip_cm > 0 AND hip_cm < 300)),
    shoulder_cm    REAL CHECK (shoulder_cm IS NULL OR (shoulder_cm > 0 AND shoulder_cm < 200)),
    arm_cm         REAL CHECK (arm_cm IS NULL OR (arm_cm > 0 AND arm_cm < 150)),
    thigh_cm       REAL CHECK (thigh_cm IS NULL OR (thigh_cm > 0 AND thigh_cm < 200)),
    shoe_size      TEXT,
    measured_by    TEXT NOT NULL,
    measured_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    source_code    TEXT,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(measured_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_body_measure_user   ON body_measurements(user_uid);
CREATE INDEX IF NOT EXISTS idx_body_measure_time   ON body_measurements(measured_at);
CREATE INDEX IF NOT EXISTS idx_body_measure_source ON body_measurements(source_code);
CREATE INDEX IF NOT EXISTS idx_body_measure_by     ON body_measurements(measured_by);

-- Distinguishing marks: mole / scar / tattoo / birthmark on a named part ----

CREATE TABLE IF NOT EXISTS physical_marks (
    mark_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid    INTEGER NOT NULL,
    mark_type   TEXT NOT NULL
                CHECK (mark_type IN ('mole', 'scar', 'tattoo', 'birthmark', 'deformity', 'surgery', 'other')),
    part_code   TEXT NOT NULL,
    side        TEXT NOT NULL DEFAULT 'na'
                CHECK (side IN ('left', 'right', 'center', 'both', 'na')),
    size_cm     REAL CHECK (size_cm IS NULL OR size_cm >= 0),
    color       TEXT,
    description TEXT,
    visible     INTEGER NOT NULL DEFAULT 1 CHECK (visible IN (0, 1)),
    recorded_by TEXT NOT NULL,
    recorded_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(part_code)   REFERENCES body_part_catalog(part_code) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(recorded_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_body_mark_user ON physical_marks(user_uid);
CREATE INDEX IF NOT EXISTS idx_body_mark_part ON physical_marks(part_code);
CREATE INDEX IF NOT EXISTS idx_body_mark_type ON physical_marks(mark_type);
CREATE INDEX IF NOT EXISTS idx_body_mark_by   ON physical_marks(recorded_by);

-- Disability, including the affected part ("disabled {kon sa part}") --------

CREATE TABLE IF NOT EXISTS disability_records (
    disability_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid        INTEGER NOT NULL,
    disability_type TEXT NOT NULL
                    CHECK (disability_type IN ('physical', 'visual', 'hearing', 'speech',
                                               'cognitive', 'multiple', 'other')),
    part_code       TEXT NOT NULL,
    condition_name  TEXT,
    severity        TEXT NOT NULL DEFAULT 'moderate'
                    CHECK (severity IN ('mild', 'moderate', 'severe', 'complete', 'unknown')),
    disability_pct  REAL CHECK (disability_pct IS NULL OR (disability_pct >= 0 AND disability_pct <= 100)),
    since_date      TEXT,                       -- YYYY-MM-DD
    aid_used        TEXT,
    certified       INTEGER NOT NULL DEFAULT 0 CHECK (certified IN (0, 1)),
    certificate_ref TEXT,
    source_code     TEXT,
    recorded_by     TEXT NOT NULL,
    recorded_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(part_code)   REFERENCES body_part_catalog(part_code) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(recorded_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_disability_user   ON disability_records(user_uid);
CREATE INDEX IF NOT EXISTS idx_disability_part   ON disability_records(part_code);
CREATE INDEX IF NOT EXISTS idx_disability_type   ON disability_records(disability_type);
CREATE INDEX IF NOT EXISTS idx_disability_cert   ON disability_records(certified);
CREATE INDEX IF NOT EXISTS idx_disability_source ON disability_records(source_code);
CREATE INDEX IF NOT EXISTS idx_disability_by     ON disability_records(recorded_by);

CREATE TABLE IF NOT EXISTS assistive_devices (
    device_id     INTEGER PRIMARY KEY AUTOINCREMENT,
    disability_id INTEGER NOT NULL,
    device_type   TEXT NOT NULL
                  CHECK (device_type IN ('wheelchair', 'crutch', 'walker', 'hearing_aid',
                                         'glasses', 'prosthetic', 'orthosis', 'other')),
    device_ref    TEXT,
    issued_on     TEXT,
    status        TEXT NOT NULL DEFAULT 'active'
                  CHECK (status IN ('active', 'repair', 'replaced', 'lost')),
    notes         TEXT,
    recorded_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(disability_id) REFERENCES disability_records(disability_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_assistive_disability ON assistive_devices(disability_id);

-- Medical history (documented only) ------------------------------------------

CREATE TABLE IF NOT EXISTS medical_conditions (
    condition_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid       INTEGER NOT NULL,
    condition_name TEXT NOT NULL,
    category       TEXT NOT NULL DEFAULT 'other'
                   CHECK (category IN ('chronic', 'acute', 'allergy', 'genetic', 'infectious', 'other')),
    diagnosed_on   TEXT,
    status         TEXT NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active', 'managed', 'resolved', 'unknown')),
    medications    TEXT,
    source_code    TEXT,
    recorded_by    TEXT,
    recorded_at    DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(recorded_by) REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_medical_user   ON medical_conditions(user_uid);
CREATE INDEX IF NOT EXISTS idx_medical_status ON medical_conditions(status);
CREATE INDEX IF NOT EXISTS idx_medical_source ON medical_conditions(source_code);
CREATE INDEX IF NOT EXISTS idx_medical_by     ON medical_conditions(recorded_by);

CREATE TABLE IF NOT EXISTS vision_dental_profile (
    vision_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid     INTEGER NOT NULL UNIQUE,
    vision_left  TEXT,
    vision_right TEXT,
    colour_blind INTEGER NOT NULL DEFAULT 0 CHECK (colour_blind IN (0, 1)),
    dental_notes TEXT,
    last_exam    TEXT,
    source_code  TEXT,
    FOREIGN KEY(user_uid)    REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(source_code) REFERENCES data_sources(source_code) ON DELETE SET NULL ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_vision_dental_user   ON vision_dental_profile(user_uid);
CREATE INDEX IF NOT EXISTS idx_vision_dental_source ON vision_dental_profile(source_code);

-- Photos are metadata pointers to encrypted attachments, never raw images ---

CREATE TABLE IF NOT EXISTS body_photos (
    photo_id       INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid       INTEGER NOT NULL,
    attachment_id  INTEGER,
    view_angle     TEXT NOT NULL DEFAULT 'front'
                   CHECK (view_angle IN ('front', 'side', 'back', 'detail', 'other')),
    part_code      TEXT,
    encrypted_path TEXT NOT NULL,
    sha256_hash    TEXT NOT NULL
                   CHECK (length(trim(sha256_hash)) >= 4 AND sha256_hash NOT GLOB '*[^0-9A-Fa-f]*'),
    captured_at    DATETIME,
    recorded_by    TEXT,
    FOREIGN KEY(user_uid)      REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(attachment_id) REFERENCES attachments(attachment_id) ON DELETE SET NULL,
    FOREIGN KEY(part_code)     REFERENCES body_part_catalog(part_code) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY(recorded_by)   REFERENCES user_roles(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
    UNIQUE(user_uid, sha256_hash)
);

CREATE INDEX IF NOT EXISTS idx_body_photo_user   ON body_photos(user_uid);
CREATE INDEX IF NOT EXISTS idx_body_photo_attach ON body_photos(attachment_id);
CREATE INDEX IF NOT EXISTS idx_body_photo_part   ON body_photos(part_code);
CREATE INDEX IF NOT EXISTS idx_body_photo_hash   ON body_photos(sha256_hash);
CREATE INDEX IF NOT EXISTS idx_body_photo_by     ON body_photos(recorded_by);

-- Every body-field edit is auditable -----------------------------------------

CREATE TABLE IF NOT EXISTS body_change_history (
    change_id  INTEGER PRIMARY KEY AUTOINCREMENT,
    user_uid   INTEGER NOT NULL,
    table_name TEXT NOT NULL,
    field_name TEXT NOT NULL,
    old_value  TEXT,
    new_value  TEXT,
    changed_by TEXT NOT NULL,
    changed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(user_uid)   REFERENCES indian_user_master(user_uid) ON DELETE CASCADE,
    FOREIGN KEY(changed_by) REFERENCES user_roles(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_body_change_user ON body_change_history(user_uid);
CREATE INDEX IF NOT EXISTS idx_body_change_time ON body_change_history(changed_at);
CREATE INDEX IF NOT EXISTS idx_body_change_by   ON body_change_history(changed_by);

CREATE TRIGGER IF NOT EXISTS trg_body_change_no_update
BEFORE UPDATE ON body_change_history
BEGIN
    SELECT RAISE(ABORT, 'body_change_history is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_body_change_no_delete
BEFORE DELETE ON body_change_history
BEGIN
    SELECT RAISE(ABORT, 'body_change_history is immutable and append-only');
END;

CREATE TRIGGER IF NOT EXISTS trg_body_profiles_audit_height
AFTER UPDATE OF height_cm ON body_profiles
WHEN old.height_cm IS NOT new.height_cm
BEGIN
    INSERT INTO body_change_history(user_uid, table_name, field_name, old_value, new_value, changed_by)
    VALUES (new.user_uid, 'body_profiles', 'height_cm', CAST(old.height_cm AS TEXT), CAST(new.height_cm AS TEXT), COALESCE(new.updated_by, 'system'));
END;

CREATE TRIGGER IF NOT EXISTS trg_body_profiles_audit_weight
AFTER UPDATE OF weight_kg ON body_profiles
WHEN old.weight_kg IS NOT new.weight_kg
BEGIN
    INSERT INTO body_change_history(user_uid, table_name, field_name, old_value, new_value, changed_by)
    VALUES (new.user_uid, 'body_profiles', 'weight_kg', CAST(old.weight_kg AS TEXT), CAST(new.weight_kg AS TEXT), COALESCE(new.updated_by, 'system'));
END;

CREATE TRIGGER IF NOT EXISTS trg_body_profiles_audit_blood
AFTER UPDATE OF blood_group ON body_profiles
WHEN old.blood_group IS NOT new.blood_group
BEGIN
    INSERT INTO body_change_history(user_uid, table_name, field_name, old_value, new_value, changed_by)
    VALUES (new.user_uid, 'body_profiles', 'blood_group', old.blood_group, new.blood_group, COALESCE(new.updated_by, 'system'));
END;

CREATE TRIGGER IF NOT EXISTS trg_body_profiles_audit_frame
AFTER UPDATE OF body_frame ON body_profiles
WHEN old.body_frame IS NOT new.body_frame
BEGIN
    INSERT INTO body_change_history(user_uid, table_name, field_name, old_value, new_value, changed_by)
    VALUES (new.user_uid, 'body_profiles', 'body_frame', old.body_frame, new.body_frame, COALESCE(new.updated_by, 'system'));
END;
