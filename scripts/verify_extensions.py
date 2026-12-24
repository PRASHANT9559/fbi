#!/usr/bin/env python3
"""
Verification suite for governance additions (00-28), restricted views, RBAC,
evidence chain, privacy lifecycle, vault timer safeguards, migration checksums,
and contentless FTS5 backfill. Uses Python stdlib only.
"""

import pathlib
import sqlite3
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEMA = ROOT / "database" / "database_schema.sql"

EXPECTED_NEW_TABLES = {
    # 29_body_profile.sql — physical profile, marks, disability & medical history
    "body_part_catalog",
    "body_profiles",
    "body_measurements",
    "physical_marks",
    "disability_records",
    "assistive_devices",
    "medical_conditions",
    "vision_dental_profile",
    "body_photos",
    "body_change_history",
    # 00 / 02 / 04 / 05 / 08 / 12 / 13 / 14 / 15 / 17 / 20 / 21 domain additions
    "database_config_profiles",
    "runtime_diagnostics",
    "relationship_evidence",
    "relationship_reviews",
    "alias_verification_history",
    "financial_data_imports",
    "financial_review_history",
    "audit_log_archive",
    "user_activity_sessions",
    "vehicle_record_reviews",
    "vehicle_data_quality",
    "financial_import_batches",
    "financial_verification_history",
    "communications_import_audit",
    "source_integrity_checks",
    "source_verification_history",
    "data_expiry_queue",
    "field_report_reviews",
    "location_data_retention",
    "geo_data_sources",
    "geo_cache_versions",
    "report_versions",
    "report_access_audit",
    "dashboard_preferences",
    # 01 / 03 / 06 / 07 / 09 / 10 / 16 / 18 / 19 hardening
    "field_classifications",
    "identity_review_history",
    "identity_merge_audit",
    "login_audit",
    "security_incidents",
    "case_status_history",
    "case_reviews",
    "alert_rules",
    "alert_acknowledgements",
    "alert_history",
    "schema_migration_history",
    "graph_review_history",
    "prediction_evaluations",
    "task_comments",
    "task_status_history",
    "sync_conflicts",
    "key_rotation_history",
    "security_incident_reviews",
    # 22_privacy_compliance
    "retention_policies",
    "deletion_requests",
    "data_access_requests",
    "processing_purposes",
    "consent_history",
    # 23_evidence_chain
    "evidence_chain",
    "evidence_verification",
    "evidence_transfers",
    "evidence_hash_history",
    # 24_access_control
    "role_permissions",
    "user_permission_overrides",
    "access_policies",
    "permission_audit",
    # 25_data_quality
    "validation_rules",
    "validation_runs",
    "data_quality_issues",
    "record_review_history",
    # 26_import_pipeline
    "import_batches",
    "import_files",
    "import_validation_errors",
    "import_processing_history",
    # 27_backup_recovery
    "backup_history",
    "restore_history",
    "database_health_checks",
    "integrity_check_history",
    # 28_online_cache
    "online_enrichment_cache",
}

EXPECTED_VIEWS = {
    "social_media_profile",
    "social_media_profile_restricted",
    "finance_profile",
    "finance_profile_restricted",
    "crypto_profile",
    "master_profile_360",
    "master_profile_restricted",
    "case_summary_view",
    "data_quality_summary_view",
}


def main() -> int:
    failures: list[str] = []

    def check(name: str, condition: bool, detail: str = "") -> None:
        tag = "PASS" if condition else "FAIL"
        print(f"[{tag}] {name}" + (f" — {detail}" if detail else ""))
        if not condition:
            failures.append(name)

    conn = sqlite3.connect(":memory:")
    conn.executescript(SCHEMA.read_text(encoding="utf-8"))

    all_tables = {
        r[0]
        for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table'")
    }
    user_tables = {
        t
        for t in all_tables
        if t != "sqlite_sequence"
        and t != "records_fts"
        and not t.startswith("records_fts_")
    }
    views = {
        r[0]
        for r in conn.execute("SELECT name FROM sqlite_master WHERE type='view'")
    }

    check(
        "all P0/P1 & hardening tables created",
        EXPECTED_NEW_TABLES <= user_tables,
        f"missing={sorted(EXPECTED_NEW_TABLES - user_tables)}",
    )
    check(
        "all expected views created",
        EXPECTED_VIEWS <= views,
        f"missing={sorted(EXPECTED_VIEWS - views)}",
    )
    check(
        "verified user-table count is 147",
        len(user_tables) == 147,
        f"actual={len(user_tables)}",
    )
    print(
        f"[INFO] Verified counts — user_tables={len(user_tables)}, "
        f"views={len(views)}, raw_sqlite_tables={len(all_tables)}"
    )

    # Restricted view must not expose raw PII identifiers
    restricted_cols = {
        r[1] for r in conn.execute("PRAGMA table_info(master_profile_restricted)")
    }
    forbidden = {
        "aadhaar_id",
        "pan_number",
        "passport_no",
        "driving_license_no",
        "upi_handles",
        "last_known_ip",
    }
    check(
        "master_profile_restricted hides sensitive raw PII columns",
        restricted_cols.isdisjoint(forbidden),
        f"exposed={sorted(restricted_cols & forbidden)}",
    )

    # Migration checksums must all be populated
    null_checksums = conn.execute(
        "SELECT COUNT(*) FROM schema_migrations WHERE checksum IS NULL OR TRIM(checksum) = ''"
    ).fetchone()[0]
    check("schema_migrations have non-empty checksums", null_checksums == 0, f"null={null_checksums}")

    # Seed checks
    check(
        "RBAC default role_permissions seeded",
        conn.execute("SELECT COUNT(*) FROM role_permissions").fetchone()[0] >= 10,
    )
    check(
        "field_classifications seeded",
        conn.execute("SELECT COUNT(*) FROM field_classifications").fetchone()[0] >= 8,
    )
    check(
        "validation_rules seeded",
        conn.execute("SELECT COUNT(*) FROM validation_rules").fetchone()[0] >= 4,
    )
    check(
        "retention_policies seeded",
        conn.execute("SELECT COUNT(*) FROM retention_policies").fetchone()[0] >= 3,
    )
    check(
        "database_config_profiles seeded",
        conn.execute("SELECT COUNT(*) FROM database_config_profiles").fetchone()[0] >= 1,
    )
    check(
        "geo_data_sources seeded",
        conn.execute("SELECT COUNT(*) FROM geo_data_sources").fetchone()[0] >= 3,
    )
    check(
        "body_part_catalog seeded",
        conn.execute("SELECT COUNT(*) FROM body_part_catalog").fetchone()[0] >= 16,
    )

    # Vault timer accidental-deletion safeguard CHECK test
    conn.execute("INSERT INTO user_roles(user_id, role) VALUES('admin1', 'Admin')")
    conn.execute("INSERT INTO vault_timers(user_id, interval_days) VALUES('admin1', 30)")
    row = conn.execute(
        "SELECT requires_confirmation, recovery_policy, grace_period_hours FROM vault_timers WHERE user_id='admin1'"
    ).fetchone()
    check(
        "vault_timers default requires_confirmation & grace period",
        row == (1, "require_confirm", 24),
        str(row),
    )
    try:
        conn.execute(
            "INSERT INTO vault_timers(user_id, interval_days, recovery_policy) VALUES('admin1', 30, 'bad_policy')"
        )
        check("vault_timers rejects invalid recovery_policy", False)
    except sqlite3.IntegrityError:
        check("vault_timers rejects invalid recovery_policy", True)

    # Insert master record, test restricted view masking & FTS backfill
    conn.execute(
        "INSERT INTO indian_user_master(full_name, primary_mobile, pan_number, aadhaar_id, pincode, state, village_city)"
        " VALUES('Asha Rani', '9876543210', 'ABCDE1234F', '123456789012', '110017', 'Delhi', 'Saket')"
    )
    masked_row = conn.execute(
        "SELECT mobile_masked, pan_status, aadhaar_status FROM master_profile_restricted WHERE full_name='Asha Rani'"
    ).fetchone()
    check(
        "master_profile_restricted masks mobile and redacts IDs",
        masked_row == ("XXXXXX3210", "PRESENT", "PRESENT"),
        str(masked_row),
    )

    # Simulate legacy unindexed row (bypass trigger, then run contentless backfill)
    conn.execute("DROP TRIGGER ai_master")
    conn.execute(
        "INSERT INTO indian_user_master(full_name, primary_mobile, pan_number, pincode, state, village_city)"
        " VALUES('Bharat Kumar', '9911223344', 'XYZAB1234C', '226001', 'UP', 'Lucknow')"
    )
    before_hits = conn.execute(
        "SELECT rowid FROM records_fts WHERE records_fts MATCH '\"Bharat\"'"
    ).fetchall()
    check("untriggered row initially missing from FTS5", before_hits == [])
    conn.execute(
        "INSERT INTO records_fts(rowid, search_text) "
        "SELECT m.user_uid, "
        "COALESCE(m.full_name, '') || ' ' || COALESCE(m.father_name, '') || ' ' || "
        "COALESCE(m.mother_name, '') || ' ' || COALESCE(m.spouse_name, '') || ' ' || "
        "COALESCE(m.primary_mobile, '') || ' ' || COALESCE(m.alt_mobile, '') || ' ' || "
        "COALESCE(m.whatsapp_number, '') || ' ' || COALESCE(m.truecaller_name, '') || ' ' || "
        "COALESCE(m.primary_email, '') || ' ' || COALESCE(m.alt_email, '') || ' ' || "
        "COALESCE(m.street_locality, '') || ' ' || COALESCE(m.village_city, '') || ' ' || "
        "COALESCE(m.district, '') || ' ' || COALESCE(m.state, '') || ' ' || "
        "COALESCE(m.pincode, '') || ' ' || COALESCE(m.pan_number, '') || ' ' || "
        "COALESCE(m.aadhaar_id, '') || ' ' || COALESCE(m.passport_no, '') || ' ' || "
        "COALESCE(m.ration_card_no, '') || ' ' || COALESCE(m.uan_epfo_no, '') || ' ' || "
        "COALESCE(m.abha_health_id, '') || ' ' || COALESCE(m.instagram_id, '') || ' ' || "
        "COALESCE(m.facebook_url, '') || ' ' || COALESCE(m.twitter_x_handle, '') || ' ' || "
        "COALESCE(m.linkedin_url, '') || ' ' || COALESCE(m.telegram_username, '') || ' ' || "
        "COALESCE(m.voter_epic_no, '') || ' ' || COALESCE(m.driving_license_no, '') || ' ' || "
        "COALESCE(m.vehicle_rc_numbers, '') || ' ' || COALESCE(m.upi_handles, '') || ' ' || "
        "COALESCE(m.bank_name, '') || ' ' || COALESCE(m.ifsc_code, '') || ' ' || "
        "COALESCE(m.gstin_number, '') || ' ' || COALESCE(m.company_organization, '') || ' ' || "
        "COALESCE(m.device_model, '') || ' ' || COALESCE(m.last_known_ip, '') "
        "FROM indian_user_master m WHERE m.user_uid NOT IN (SELECT rowid FROM records_fts)"
    )
    fts_hits = conn.execute(
        "SELECT rowid FROM records_fts WHERE records_fts MATCH '\"Bharat\"'"
    ).fetchall()
    check("contentless FTS5 backfill restores missing rows", len(fts_hits) == 1, str(fts_hits))
    uid = conn.execute("SELECT user_uid FROM indian_user_master WHERE full_name='Asha Rani'").fetchone()[0]

    # End-to-end sample insert across P0/P1 tables + FK check
    conn.execute(
        "INSERT INTO cases(case_name, created_by) VALUES('Op Verify', 'admin1')"
    )
    case_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
    conn.execute(
        "INSERT INTO evidence_chain(case_id, item_label, sha256_hash, collected_by, current_custodian)"
        " VALUES(?, 'CDR CSV', 'deadbeef', 'admin1', 'admin1')",
        (case_id,),
    )
    conn.execute(
        "INSERT INTO deletion_requests(user_uid, requested_by, reason) VALUES(?, 'admin1', 'DPDP test')",
        (uid,),
    )
    conn.execute(
        "INSERT INTO import_batches(batch_name, source_code, imported_by) VALUES('Batch 1', 'manual', 'admin1')"
    )
    conn.execute(
        "INSERT INTO backup_history(backup_path, sha256_hash, created_by) VALUES('/tmp/b1.db', 'abcd', 'admin1')"
    )
    fk_issues = conn.execute("PRAGMA foreign_key_check").fetchall()
    check("PRAGMA foreign_key_check reports zero violations", fk_issues == [], str(fk_issues))

    # Audit fixes verification: page_size=65536, zero unindexed FKs, cross-shard links,
    # partial unique indexes, immutability triggers, custody sync & body_change_history
    import tempfile
    with tempfile.NamedTemporaryFile(suffix=".db") as tf:
        file_conn = sqlite3.connect(tf.name)
        file_conn.executescript(SCHEMA.read_text(encoding="utf-8"))
        ps = file_conn.execute("PRAGMA page_size").fetchone()[0]
        check("00_pragmas sets page_size=65536 before WAL", ps == 65536, f"page_size={ps}")
        file_conn.close()

    unindexed_fks = []
    for t in sorted(user_tables):
        fks = conn.execute(f'PRAGMA foreign_key_list("{t}")').fetchall()
        idx_cols = set()
        for idx_row in conn.execute(f'PRAGMA index_list("{t}")').fetchall():
            cols = [c[2] for c in conn.execute(f'PRAGMA index_info("{idx_row[1]}")').fetchall()]
            if cols:
                idx_cols.add(cols[0])
        pks = [r[1] for r in conn.execute(f'PRAGMA table_info("{t}")').fetchall() if r[5] == 1]
        for fk in fks:
            if fk[3] not in idx_cols and fk[3] not in pks:
                unindexed_fks.append(f"{t}.{fk[3]}->{fk[2]}.{fk[4]}")
    check("zero unindexed foreign keys across all tables", unindexed_fks == [], str(unindexed_fks))

    # Cross-shard identity link succeeds with foreign_keys = ON
    conn.execute(
        "INSERT INTO identity_links(canonical_uid, canonical_shard_id, duplicate_uid, duplicate_shard_id, match_method, status)"
        " VALUES(?, 1, 999999, 7, 'mobile', 'confirmed')",
        (uid,),
    )
    check("cross-shard identity_links insert succeeds with FK ON", True)

    # Nullable UNIQUE bug fix on entity_tags
    conn.execute("INSERT INTO entity_tags(tag_id, user_uid) VALUES(1, ?)", (uid,))
    try:
        conn.execute("INSERT INTO entity_tags(tag_id, user_uid) VALUES(1, ?)", (uid,))
        check("entity_tags blocks duplicate user-only tags", False)
    except sqlite3.IntegrityError:
        check("entity_tags blocks duplicate user-only tags", True)

    # cases.status + body_part_catalog.is_custom + body_profiles audit trigger
    case_row = conn.execute("SELECT status, priority FROM cases WHERE case_id=?", (case_id,)).fetchone()
    check("cases has default status & priority", case_row == ("open", "medium"), str(case_row))
    bp_custom = conn.execute("SELECT is_custom FROM body_part_catalog WHERE part_code='head'").fetchone()[0]
    check("body_part_catalog has is_custom=0 on seeds", bp_custom == 0)
    conn.execute("INSERT INTO body_profiles(user_uid, height_cm, updated_by) VALUES(?, 165.0, 'admin1')", (uid,))
    conn.execute("UPDATE body_profiles SET height_cm = 166.5, updated_by = 'admin1' WHERE user_uid = ?", (uid,))
    audit_rows = conn.execute(
        "SELECT field_name, old_value, new_value FROM body_change_history WHERE user_uid=?", (uid,)
    ).fetchall()
    check("body_profiles update auto-logs to body_change_history", len(audit_rows) == 1, str(audit_rows))

    # pincode_cache rejects invalid non-digit pincode
    try:
        conn.execute("INSERT INTO pincode_cache(pincode, state, source) VALUES('abcdef', 'Delhi', 'postal_api')")
        check("pincode_cache rejects non-digit pincodes", False)
    except sqlite3.IntegrityError:
        check("pincode_cache rejects non-digit pincodes", True)

    # evidence_chain immutability + transfer custodian sync
    ev_id = conn.execute("SELECT evidence_id FROM evidence_chain WHERE case_id=?", (case_id,)).fetchone()[0]
    try:
        conn.execute("DELETE FROM evidence_chain WHERE evidence_id=?", (ev_id,))
        check("evidence_chain blocks DELETE", False)
    except sqlite3.DatabaseError:
        check("evidence_chain blocks DELETE", True)
    conn.execute("INSERT INTO user_roles(user_id, role) VALUES('analyst1', 'Analyst')")
    conn.execute(
        "INSERT INTO evidence_transfers(evidence_id, from_custodian, to_custodian, reason, transfer_hash)"
        " VALUES(?, 'admin1', 'analyst1', 'Lab review', '1234abcd')",
        (ev_id,),
    )
    conn.execute("UPDATE evidence_transfers SET status='accepted' WHERE evidence_id=?", (ev_id,))
    new_custodian = conn.execute("SELECT current_custodian, custody_status FROM evidence_chain WHERE evidence_id=?", (ev_id,)).fetchone()
    check("evidence_transfers acceptance syncs evidence_chain custodian", new_custodian == ("analyst1", "transferred"), str(new_custodian))

    print("\nRESULT:", "ALL EXTENSION CHECKS PASSED" if not failures else f"{len(failures)} CHECK(S) FAILED")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
