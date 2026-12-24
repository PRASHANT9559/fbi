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
