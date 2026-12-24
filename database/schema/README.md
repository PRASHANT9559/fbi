# Database schema — split by domain

`database/database_schema.sql` is a **generated file**. The source of truth is
the numbered SQL files in this folder (`00`–`29`). The crypto tables in
`05_finance.sql` have a Dart UI at `lib/screens/financial/crypto_screen.dart` (Financial
Intelligence hub) and the online hybrid cache in `28_online_cache.sql` powers
opt-in OSINT/enrichment via `lib/data/online/`. Note that Flutter's
`lib/data/offline/local_database.dart` (`fbi_local.db`) persists device-local generic
governance/extension tables (`lib/models/governance.dart`,
`lib/models/schema_extensions.dart`) plus local-only `encrypted_drafts` and
`record_attachments`, while the SQLite shards (`part_*.db`, any count)
use `database/database_schema.sql` directly via Rust FFI (`rust-core/src/database.rs`).

Regenerate and verify after editing any part:

```bash
python3 scripts/build_schema.py
python3 scripts/verify_extensions.py
```

## Files (load in this exact order)

### Core (00–11)

| # | File | Domain / contents |
|---|---|---|
| 00 | `00_pragmas.sql` | Page size (set before WAL), WAL, busy_timeout, foreign keys, `database_config_profiles`, `runtime_diagnostics` — must run first |
| 01 | `01_personal_master.sql` | `indian_user_master` + indexes + FTS5 + sync/updated_at triggers + `field_classifications` |
| 02 | `02_relationship.sql` | `relation_types` (+ 47 seed rows + reciprocal mappings), `family_relationships` (with cross-shard `related_shard_id`), `relation_validity`, `relationship_evidence`, `relationship_reviews` |
| 03 | `03_identity.sql` | `identity_links`, `identity_review_history`, `identity_merge_audit` (cross-shard UID + shard ID support) |
| 04 | `04_social_media.sql` | `aliases` (`COLLATE NOCASE`), `alias_verification_history` + `social_media_profile` / `social_media_profile_restricted` views |
| 05 | `05_finance.sql` | Crypto layer: `crypto_wallets`, `crypto_transactions`, `crypto_exchange_accounts`, `crypto_alerts`, `financial_data_imports`, `financial_review_history` + `finance_profile` / `finance_profile_restricted` / `crypto_profile` views |
| 06 | `06_team_security.sql` | `user_roles` (with `'system'` seed), `device_sessions`, `export_audit`, `login_audit`, `security_incidents` |
| 07 | `07_cases.sql` | `local_edits`, `cases` (with `status` & `priority`), `case_nodes`, `case_links` (same-case trigger), `attachments`, `case_assignments`, `notes`, `case_status_history`, `case_reviews` |
| 08 | `08_search_audit.sql` | `audit_log` (immutable), `search_history`, `saved_searches`, `activity_log`, `bookmarks`, `audit_log_archive` (immutable), `user_activity_sessions` |
| 09 | `09_alerts.sql` | `watchlist`, `alert_rules`, `alerts` (linked to `rule_id`), `alert_acknowledgements`, `alert_history` |
| 10 | `10_governance.sql` | `data_sources`, `tags`, `entity_tags` (partial unique indexes), `consent_records`, `schema_migrations`, `schema_migration_history`, `sync_state` |
| 11 | `11_views.sql` | `master_profile_360`, `master_profile_restricted` (minimum-field masked view), `case_summary_view` |

### Domain extensions & Governance hardening (12–29)

| # | File | Tables / Views |
|---|---|---|
| 12 | `12_vehicles.sql` | `vehicles`, `vehicle_ownership_history`, `vehicle_record_reviews`, `vehicle_data_quality` |
| 13 | `13_financial_intelligence.sql` | `financial_import_batches`, `bank_accounts`, `upi_accounts`, `upi_transactions`, `gst_profiles`, `benami_assets`, `financial_verification_history` |
| 14 | `14_communications.sql` | `tower_cells`, `communications_import_audit`, `cdr_records` (FK to `tower_cells`), `sim_events`, `imei_devices`, `source_integrity_checks` |
| 15 | `15_social_digital.sql` | `social_accounts`, `social_posts`, `email_breaches`, `device_fingerprints`, `darkweb_mentions`, `username_links`, `source_verification_history`, `data_expiry_queue` |
| 16 | `16_graph_analytics.sql` | `graph_snapshots`, `community_memberships`, `graph_edge_history`, `predicted_links`, `graph_review_history`, `prediction_evaluations` |
| 17 | `17_field_ops.sql` | `geofences`, `geofence_hits`, `gps_pins`, `proximity_events`, `field_reports`, `field_report_reviews`, `location_data_retention` |
| 18 | `18_team_tasks.sql` | `case_tasks`, `p2p_sync_state`, `task_comments`, `task_status_history`, `sync_conflicts` |
| 19 | `19_security_vault.sql` | `tamper_events`, `vault_timers` (single armed timer per user + safeguards), `qr_share_audit`, `biometric_keys`, `key_rotation_history`, `security_incident_reviews` |
| 20 | `20_map_geo.sql` | `geo_data_sources`, `pincode_cache` (strict 6-digit India PIN), `migration_trails`, `geo_cache_versions` |
| 21 | `21_reports.sql` | `intel_reports`, `dashboard_cache`, `report_versions` (immutable + snapshot), `report_access_audit` (immutable), `dashboard_preferences` |
| 22 | `22_privacy_compliance.sql` | `retention_policies`, `deletion_requests`, `data_access_requests`, `processing_purposes`, `consent_history` |
| 23 | `23_evidence_chain.sql` | `evidence_chain` (immutable provenance), `evidence_verification` (immutable), `evidence_transfers` (custodian sync), `evidence_hash_history` (immutable) |
| 24 | `24_access_control.sql` | `role_permissions`, `user_permission_overrides`, `access_policies`, `permission_audit` (immutable) |
| 25 | `25_data_quality.sql` | `validation_rules` (+9 Indian ID rules), `validation_runs`, `data_quality_issues`, `record_review_history` + `data_quality_summary_view` |
| 26 | `26_import_pipeline.sql` | `import_batches`, `import_files`, `import_validation_errors`, `import_processing_history` |
| 27 | `27_backup_recovery.sql` | `backup_history`, `restore_history`, `database_health_checks`, `integrity_check_history` |
| 28 | `28_online_cache.sql` | `online_enrichment_cache` |
| 29 | `29_body_profile.sql` | `body_part_catalog` (+ 27 seed rows & `is_custom`), `body_profiles`, `body_measurements`, `physical_marks`, `disability_records`, `assistive_devices`, `medical_conditions`, `vision_dental_profile`, `body_photos`, `body_change_history` |

`29_body_profile.sql` loads last (after `28_*`) because it references `indian_user_master`,
`user_roles`, `attachments` and `data_sources`, all created earlier.

## Verified SQLite object counts

Verified directly from `CREATE TABLE` / `CREATE VIEW` in `scripts/verify_extensions.py` (excluding views and FTS5 shadow tables from the user-table count):

- **147 user tables** (70 original + 43 P0/P1/hardening + 24 domain review/integrity + 10 body)
- **9 views** (`social_media_profile`, `social_media_profile_restricted`, `finance_profile`, `finance_profile_restricted`, `crypto_profile`, `master_profile_360`, `master_profile_restricted`, `case_summary_view`, `data_quality_summary_view`)
- **153 raw SQLite table entries** (147 user tables + `records_fts` + 4 FTS5 shadow tables + `sqlite_sequence`)

## Why the order matters

- `user_roles` (06) must exist before `case_assignments` (07), `case_tasks` (18), `security_vault` (19) and `user_permission_overrides` (24).
- `cases` (07) and `attachments` (07) must exist before `evidence_chain` (23), CDR, GPS pins and case tasks.
- `data_sources` (10) must exist before `import_batches` (26).
- `security_incidents` (06) must exist before `security_incident_reviews` (19).
- `data_quality_summary_view` lives in `25_data_quality.sql` alongside `data_quality_issues` so the base table already exists when the view is created.

## Truth rule

Every extension table can be empty. The app must never synthesise a vehicle,
transaction, CDR event, breach hit or prediction score just to fill a screen.
