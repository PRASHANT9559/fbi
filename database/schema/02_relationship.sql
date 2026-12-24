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
