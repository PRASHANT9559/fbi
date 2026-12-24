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
