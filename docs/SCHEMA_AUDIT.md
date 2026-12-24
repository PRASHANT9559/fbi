# Database Schema Audit & Upgrade Plan (`database/schema/`)

> **Scope:** Complete read-through and static/SQLite verification of all **31 files** in `database/schema/` (`README.md`, `00_pragmas.sql`–`28_online_cache.sql`, `body.sql`), cross-checked against `database/database_schema.sql`, `scripts/build_schema.py`, `scripts/create_database.py`, `scripts/verify_core.py`, `scripts/verify_extensions.py`, `rust-core/src/database.rs`, `lib/data/offline/local_database.dart`, `lib/models/governance.dart`, and `lib/models/schema_extensions.dart`.

---

## 1. Verified Schema Inventory & Baseline Facts

- **Files in `database/schema/`:** `31` (`1` `README.md` + `30` `.sql` files totaling `4,223` lines across the directory).
- **Generated `database/database_schema.sql`:** Currently in sync with `database/schema/*.sql` (`150,917` bytes).
- **SQLite objects created:**
  - `147` user tables
  - `7` views (`social_media_profile`, `finance_profile`, `crypto_profile`, `master_profile_360`, `master_profile_restricted`, `case_summary_view`, `data_quality_summary_view`)
  - `3` triggers (`ai_master`, `ad_master`, `au_master` on `indian_user_master`)
  - `153` raw SQLite `sqlite_master` table entries (`147` user tables + `records_fts` + `4` `records_fts_*` shadow tables + `sqlite_sequence`)
- **Verification scripts status (observed):**
  - `python3 scripts/verify_extensions.py`: **passes** (`user_tables=147`, `views=7`, `PRAGMA foreign_key_check = []`).
  - `python3 scripts/verify_core.py`: **fails at JNI parity check** because `app/src/main/java/com/fbi/ui/bridge/RustBridge.kt` is absent in this Flutter repo; also creates test rows in `identity_links` (`uid + 1000000`) without enabling `PRAGMA foreign_keys = ON`.

---

## 2. System-Wide / Cross-File Kamiya & Upgrades

### 2.1 Cross-Shard `user_uid` Collision & Broken Foreign Keys
- **Kami:** `indian_user_master.user_uid` har shard (`part_01.db`–`part_24.db`) me alag `INTEGER PRIMARY KEY AUTOINCREMENT` se assign hota hai (`rust-core/src/database.rs`), isliye `user_uid = 1` sabhi 24 shards me duplicate ho sakta hai. Iske bawajood `family_relationships.related_user_uid` (`02`), `identity_links.(canonical_uid, duplicate_uid)` & `identity_merge_audit.(canonical_uid, merged_uid)` (`03`), `graph_snapshots.seed_uid`, `community_memberships.user_uid`, `graph_edge_history.(from_uid, to_uid)`, `predicted_links.(source_uid, target_uid)` (`16`), aur `proximity_events.(user_a, user_b)` (`17`) local `indian_user_master(user_uid)` par `FOREIGN KEY` lagate hain. Jab `PRAGMA foreign_keys = ON` ho, kisi dusre shard ke record ko link karna **FK error se fail hoga**.
- **Upgrade:** Records ke liye globally unique ID (`shard_id + user_uid` ya deterministic UUIDv7/Snowflake ID) use karein, aur cross-shard links ke liye explicit `(target_shard_id, target_user_uid)` columns rakhein (central/local graph DB me bina same-shard FK ke).

### 2.2 Shard DB vs Local DB (`fbi_local.db`) Architecture Split & Schema Drift
- **Kami:**
  - `scripts/create_database.py` har shard (`part_01.db`..`part_24.db`) me sabhi **147 tables** banata hai — jisme device-local/app-wide tables (`user_roles`, `device_sessions`, `cases`, `search_history`, `vault_timers`, `pincode_cache`, `online_enrichment_cache`, `backup_history`, `role_permissions`) bhi shaamil hain.
  - Flutter ka `lib/data/offline/local_database.dart` (`fbi_local.db`) `database/schema/*.sql` chalane ki jagah apna hardcoded DDL chalata hai:
    - `governanceTableSpecs` (`15`) + `allExtensionTableSpecs` (`77`) = `92` tables `TEXT`-only columns se banti hain (`(id INTEGER PRIMARY KEY AUTOINCREMENT, <col> TEXT ...)`), bina `FOREIGN KEY` ya `CHECK` constraints ke.
    - `LocalDatabase` me `10` hardcoded tables hain (`relation_types`, `family_relationships`, `crypto_wallets`, `crypto_transactions`, `crypto_exchange_accounts`, `crypto_alerts`, `pincode_cache`, `online_enrichment_cache`, plus `2` Dart-only tables `encrypted_drafts` aur `record_attachments` jo `database/schema/*.sql` me hain hi nahi).
    - Baaki **47 SQL tables** (`indian_user_master`, `cases`, `case_nodes`, `case_links`, `vehicles`, `bank_accounts`, `upi_accounts`, `upi_transactions`, `gst_profiles`, `benami_assets`, `cdr_records`, `sim_events`, `imei_devices`, `tower_cells`, `social_accounts`, `social_posts`, `email_breaches`, `device_fingerprints`, `darkweb_mentions`, `username_links`, `graph_snapshots`, `community_memberships`, `graph_edge_history`, `predicted_links`, `geofences`, `geofence_hits`, `gps_pins`, `proximity_events`, `field_reports`, `case_tasks`, `p2p_sync_state`, `tamper_events`, `vault_timers`, `qr_share_audit`, `biometric_keys`, `migration_trails`, `intel_reports`, `dashboard_cache`, `audit_log`, `search_history`, `saved_searches`, `activity_log`, `bookmarks`, `watchlist`, `local_edits`, `user_roles`, `vehicle_ownership_history`) Dart `TableSpec` aur `LocalDatabase` dono me missing hain.
- **Upgrade:** Schema ko clearly do scripts/layers me split karein: `shard_schema.sql` (citizen records + FTS + shard-local metadata) aur `local_vault_schema.sql` (cases, RBAC, audit, cache, drafts, evidence custody), aur `LocalDatabase` me bhi real typed DDL + constraints execute karein.

### 2.3 Zero `ON DELETE` / `ON UPDATE` Rules & 34 Unindexed Foreign Keys
- **Kami:** Sabhi `147` tables me kisi bhi `FOREIGN KEY` par `ON DELETE` ya `ON UPDATE` action define nahi hai (sab default `NO ACTION` hain). Isse DPDP deletion (`deletion_requests`) aur record/case cleanup fail hoga. Saath hi **34 FK columns par indexes nahi hain**:
  - `aliases.source_code` (`04`)
  - `benami_assets.beneficial_owner_uid` (`13`)
  - `body_measurements.source_code`, `body_part_catalog.parent_code`, `body_photos.attachment_id`, `disability_records.source_code`, `medical_conditions.source_code`, `vision_dental_profile.source_code` (`body.sql`)
  - `case_links.source_node_id`, `case_links.target_node_id`, `case_nodes.user_uid`, `case_reviews.reviewer_id` (`07`)
  - `case_tasks.assigned_by` (`18`)
  - `crypto_exchange_accounts.linked_wallet_id` (`05`)
  - `data_quality_issues.rule_id`, `data_quality_issues.run_id` (`25`)
  - `evidence_chain.user_uid`, `evidence_chain.attachment_id` (`23`)
  - `field_report_reviews.reviewer_id` (`17`)
  - `financial_data_imports.source_code` (`05`)
  - `identity_merge_audit.merged_uid` (`03`)
  - `import_batches.source_code`, `import_validation_errors.file_id` (`26`)
  - `intel_reports.generated_by` (`21`)
  - `predicted_links.target_uid` (`16`)
  - `relation_types.reciprocal_code`, `relationship_evidence.source_code`, `relationship_reviews.reviewer_id` (`02`)
  - `schema_migration_history.migration_version` (`10`)
  - `security_incidents.agent_id` (`06`)
  - `upi_accounts.linked_account_id`, `upi_transactions.sender_uid`, `upi_transactions.receiver_uid` (`13`)
  - `vehicle_record_reviews.reviewer_id` (`12`)
- **Upgrade:** Har FK ke liye intentional `ON DELETE RESTRICT` / `CASCADE` / `SET NULL` policy define karein aur upar diye sabhi 34 FK columns par `CREATE INDEX` add karein.

### 2.4 Nullable `UNIQUE` Constraints (SQLite Duplicate Bug)
- **Kami:** SQLite me `UNIQUE` constraint `NULL` values ko distinct maanta hai, isliye in 4 tables me duplicate rows insert ho sakti hain:
  1. `entity_tags`: `UNIQUE(tag_id, user_uid, case_id)` (`10_governance.sql`) — `user_uid` ya `case_id` `NULL` hone par duplicate tags.
  2. `bank_accounts`: `UNIQUE(user_uid, account_number_masked)` (`13_financial_intelligence.sql`) — `account_number_masked IS NULL` par duplicate bank entries.
  3. `imei_devices`: `UNIQUE(imei, user_uid)` (`14_communications.sql`) — `user_uid IS NULL` par duplicate IMEI rows.
  4. `device_fingerprints`: `UNIQUE(device_id_hash, user_uid)` (`15_social_digital.sql`) — `user_uid IS NULL` par duplicate fingerprint rows.
- **Upgrade:** Partial unique indexes (`CREATE UNIQUE INDEX ... WHERE <col> IS NOT NULL` / `WHERE <col> IS NULL`) use karein.

### 2.5 Missing `updated_at` Triggers, Missing `STRICT`, & Inconsistent Actor FKs
- **Kami:**
  - `10` tables me `updated_at` column hai par koi `AFTER UPDATE` trigger nahi hai: `body_profiles`, `cases`, `dashboard_preferences`, `field_reports`, `indian_user_master`, `notes`, `p2p_sync_state`, `sync_state`, `user_roles`, `vehicles`.
  - Koi bhi table SQLite `STRICT` mode use nahi karti (SQLite 3.37+ me type safety milti hai).
  - Actor/reviewer columns (`reviewed_by`, `changed_by`, `collected_by`, `created_by`, `imported_by`, `verified_by`, `acked_by`) kuch tables me `user_roles(user_id)` ko FK karte hain aur baaki me unconstrained `TEXT` hain.
- **Upgrade:** Sabhi `updated_at` tables par `AFTER UPDATE` triggers add karein, SQLite version target (`>= 3.37`) ke hisaab se `STRICT` consider karein, aur internal actor columns ko `user_roles(user_id)` se consistently link karein.

---

## 3. File-by-File Detailed Audit (`database/schema/`)

### 0. `database/schema/README.md` (81 lines)
- **Kamiya:**
  - `body.sql` ko table me `# 29` likha gaya hai jabki section header `12–28` kehta hai ([L36-L58](file:///sdcard/download/project/fbi/database/schema/README.md#L36-L58)); load order sirf filename alphabetical sort par tika hai (`'b' > '2'`).
  - Dart UI integration section ([L4-L7](file:///sdcard/download/project/fbi/database/schema/README.md#L4-L7)) sirf `05_finance.sql` aur `28_online_cache.sql` ka zikr karta hai; `governance.dart` + `schema_extensions.dart` (92 tables) aur `LocalDatabase` (`TEXT`-only drift) ka documentation missing hai.
  - Shard vs local-vault DB separation aur cross-shard `user_uid` limits documented nahi hain.
- **Upgrades:** `body.sql` ko `29_body_profile.sql` rename karein; Dart mapping (`LocalDatabase`, `governance.dart`, `schema_extensions.dart`) aur shard/local separation ko document karein.

### 1. `database/schema/00_pragmas.sql` (62 lines)
- **Kamiya:**
  - **Critical `page_size` bug ([L16-L22](file:///sdcard/download/project/fbi/database/schema/00_pragmas.sql#L16-L22)):** `PRAGMA journal_mode = WAL;` (L16) pehle chalne se DB pages `4096` bytes par initialize ho jate hain, jisse `PRAGMA page_size = 65536;` (L22) silently fail/ignore hota hai (fresh SQLite DB par verified: `page_size=4096`). Iske vipreet `scripts/create_database.py` (L57-58) sahi order me `page_size` pehle chalata hai.
  - `PRAGMA cache_size = -64000;` ([L20](file:///sdcard/download/project/fbi/database/schema/00_pragmas.sql#L20)) 24 open shards par ~1.5 GB RAM le sakta hai.
  - `PRAGMA busy_timeout`, `PRAGMA temp_store`, `PRAGMA journal_size_limit` missing hain.
  - `database_config_profiles` ([L32-L45](file:///sdcard/download/project/fbi/database/schema/00_pragmas.sql#L32-L45)) me multiple rows par `is_active = 1` hone se rokne ka partial unique index nahi hai.
- **Upgrades:**
  - `PRAGMA page_size = 65536;` ko `PRAGMA journal_mode = WAL;` se **pehle** move karein.
  - `PRAGMA busy_timeout = 5000;` aur `PRAGMA temp_store = MEMORY;` add karein; shard-aware RAM budget config add karein.
  - `CREATE UNIQUE INDEX IF NOT EXISTS idx_single_active_db_profile ON database_config_profiles(is_active) WHERE is_active = 1;` add karein.

### 2. `database/schema/01_personal_master.sql` (469 lines)
- **Kamiya:**
  - `upi_handles` ([L134](file:///sdcard/download/project/fbi/database/schema/01_personal_master.sql#L134)) aur `vehicle_rc_numbers` ([L154](file:///sdcard/download/project/fbi/database/schema/01_personal_master.sql#L154)) comma-separated non-1NF columns hain jo `12_vehicles.sql` aur `13_financial_intelligence.sql` ke sath out-of-sync ho sakte hain.
  - Frequent search/reverse-search fields (`full_name`, `father_name`, `primary_email`, `alt_email`, `whatsapp_number`, `gstin_number`, `district`, `vehicle_rc_numbers`) indexed nahi hain (`rust-core/src/database.rs` ki `reverse_search` `LIKE '%...%'` se full shard scan karegi).
  - `records_fts` ([L220-L228](file:///sdcard/download/project/fbi/database/schema/01_personal_master.sql#L220-L228)) `content = ''` (contentless) hai aur isme `village_city`, `district`, `state`, `pincode`, `street_locality`, `spouse_name`, `truecaller_name`, `gstin_number`, `passport_no`, `ration_card_no`, `uan_epfo_no`, `abha_health_id`, `bank_name`, `ifsc_code`, `company_organization` shamil nahi hain; `ai_master`/`ad_master`/`au_master` ([L240-L442](file:///sdcard/download/project/fbi/database/schema/01_personal_master.sql#L240-L442)) 20-column concatenation ko 4 baar duplicate karte hain aur har non-FTS column update par bhi FTS row rewrite karte hain.
  - `gender`, `dob`, `latitude`/`longitude`, `pincode` par `CHECK` constraints missing hain; `updated_at` trigger, `shard_id`, aur soft-delete (`is_deleted`, `deleted_at`) missing hain.
  - `aadhaar_id` / `primary_mobile` ke liye hash column (`mobile_hash`/`aadhaar_hash`) nahi hai agar raw PII ko mask/encrypt karke lookup karna ho.
- **Upgrades:**
  - External-content FTS5 (`content='indian_user_master'`, `content_rowid='user_uid'`) par shift karein aur multi-column FTS (`name`, `contact`, `address`, `ids`) banayein taaki `bm25` field weights use ho sakein aur native `'rebuild'` kaam kare.
  - `primary_email`, `father_name`, `district`, `gstin_number` par indexes aur `AFTER UPDATE OF ...` column-scoped FTS/timestamp triggers lagayein.
  - `CHECK` constraints (`gender`, `latitude BETWEEN -90 AND 90`, `longitude BETWEEN -180 AND 180`), `record_version`, aur soft-delete metadata add karein.

### 3. `database/schema/02_relationship.sql` (321 lines)
- **Kamiya:**
  - `family_relationships` ([L189-L225](file:///sdcard/download/project/fbi/database/schema/02_relationship.sql#L189-L225)) me self-relationship block nahi hai (`related_user_uid <> user_uid` check missing).
  - Duplicate edges `(user_uid, related_user_uid, relation_code)` rokne ka constraint nahi hai.
  - `related_user_uid` par same-shard FK cross-shard relatives ko todta hai.
  - Reciprocal seed mapping ([L114-L164](file:///sdcard/download/project/fbi/database/schema/02_relationship.sql#L114-L164)) single-code hone ke karan adhuri hai (`father -> son` only, `mother -> daughter` only, `bhatija -> chacha` only, `bahu -> sasur` only), aur `dada/dadi/nana/nani/pota/poti/nati/tau/tai/damad/sala/jeth/nanad` jaise common Indian relations missing hain.
  - `relation_validity.status` ([L260](file:///sdcard/download/project/fbi/database/schema/02_relationship.sql#L260)) par `CHECK` missing hai; `relation_types.category` par `CHECK` missing hai; `relation_types.reciprocal_code`, `relationship_evidence.source_code`, aur `relationship_reviews.reviewer_id` unindexed FKs hain; `relationship_evidence` (02) baad me banne wali `data_sources` (10) aur `relationship_reviews` (02) `user_roles` (06) ko reference karti hain.
- **Upgrades:**
  - `CHECK (related_user_uid IS NULL OR related_user_uid <> user_uid)` aur `relation_validity.status` / `relation_types.category` `CHECK` constraints add karein.
  - Partial unique index on `(user_uid, related_user_uid, relation_code)` aur single `'active'` validity constraint add karein.
  - Extended Indian kin taxonomy aur gender-aware reciprocal lookup (or many-to-many reciprocal table) + cross-shard `related_shard_id` + missing FK indexes add karein.

### 4. `database/schema/03_identity.sql` (75 lines)
- **Kamiya:**
  - Cross-shard duplicate resolution ke liye design hone ke bawajood `identity_links.(canonical_uid, duplicate_uid)` ([L30-L32](file:///sdcard/download/project/fbi/database/schema/03_identity.sql#L30-L32)) aur `identity_merge_audit.(canonical_uid, merged_uid)` ([L68-L69](file:///sdcard/download/project/fbi/database/schema/03_identity.sql#L68-L69)) local `indian_user_master` ko FK karte hain (cross-shard fail).
  - `UNIQUE(canonical_uid, duplicate_uid)` me `(A, B)` aur `(B, A)` symmetric duplicates allow hain.
  - `match_method`, `status`, aur `confidence` (`0..1`) par `CHECK` constraints nahi hain.
  - `identity_merge_audit.merged_uid` unindexed FK hai; `reviewed_by` / `merged_by` par `user_roles` FK missing hai.
- **Upgrades:** `canonical_shard_id`/`duplicate_shard_id` add karein; `confidence BETWEEN 0 AND 1`, `match_method`, aur `status` par `CHECK` lagayein; symmetric duplicate prevention, `merged_uid` index, aur `user_roles` FKs add karein.

### 5. `database/schema/04_social_media.sql` (86 lines)
- **Kamiya:**
  - `aliases` ([L12-L36](file:///sdcard/download/project/fbi/database/schema/04_social_media.sql#L12-L36)) me `alias_type`, `script`, aur `confidence` (`0..1`) par `CHECK` nahi hai.
  - `UNIQUE(user_uid, alias_name)` case-sensitive hai (`'Rajesh'` aur `'rajesh'` duplicate ho sakte hain).
  - `aliases.source_code` unindexed FK hai; `alias_verification_history.verified_by` par `user_roles` FK missing hai.
  - `social_media_profile` view ([L49-L64](file:///sdcard/download/project/fbi/database/schema/04_social_media.sql#L49-L64)) `last_known_ip` aur `telegram_user_id` bina masking ke expose karta hai.
- **Upgrades:** `alias_name COLLATE NOCASE` unique constraint, `alias_type`/`script`/`confidence` `CHECK`s, `source_code` index, aur masked social view add karein.

### 6. `database/schema/05_finance.sql` (171 lines)
- **Kamiya:**
  - Line 8 aur 131 ke comments ke vipreet `financial_data_imports` ([L149](file:///sdcard/download/project/fbi/database/schema/05_finance.sql#L149)) `10_governance.sql` ki `data_sources` table par FK rakhta hai.
  - `crypto_wallets.(chain, risk_flag)`, `crypto_transactions.(direction, is_flagged, value_inr >= 0)`, `crypto_exchange_accounts.kyc_status`, `crypto_alerts.(severity, is_read)` par `CHECK` constraints missing hain.
  - `crypto_transactions.tx_hash` ([L38](file:///sdcard/download/project/fbi/database/schema/05_finance.sql#L38)) global `UNIQUE` hai jabki multi-chain/fork transactions ke liye `UNIQUE(chain, tx_hash)` safer hai.
  - `from_address`, `to_address`, `crypto_exchange_accounts.linked_wallet_id`, aur `financial_data_imports.source_code` par indexes missing hain.
  - `finance_profile` view ([L97-L111](file:///sdcard/download/project/fbi/database/schema/05_finance.sql#L97-L111)) raw `upi_handles`/`ifsc_code`/`gstin_number` expose karta hai; Dart `LocalDatabase._cryptoDdl` FKs/checks/indexes drop karta hai.
- **Upgrades:** Sabhi enum/boolean/non-negative `CHECK`s add karein; `UNIQUE(chain, tx_hash)` aur address/FK indexes banayein; `finance_profile_restricted` view add karein; `LocalDatabase` DDL ko align karein.

### 7. `database/schema/06_team_security.sql` (134 lines)
- **Kamiya:**
  - `user_roles.permissions` JSON column ([L18](file:///sdcard/download/project/fbi/database/schema/06_team_security.sql#L18)) `24_access_control.sql` ke normalized RBAC tables se overlap/conflict karta hai.
  - `user_roles.role` par `CHECK`, `is_active`, `mfa_enrolled`, aur `updated_at` trigger missing hain.
  - `device_sessions.revoked` (`0/1`), `export_audit.(export_type, target_type, record_count >= 0)` par `CHECK` nahi hai.
  - `export_audit.file_hash`, `login_audit.(outcome, occurred_at)`, aur `security_incidents.agent_id` (unindexed FK) par indexes missing hain.
- **Upgrades:** `user_roles.permissions` ko deprecate karke `24_access_control.sql` ko single source of truth banayein; `role CHECK`, `is_active`, `updated_at` trigger, audit `CHECK`s, aur missing indexes add karein.

### 8. `database/schema/07_cases.sql` (318 lines)
- **Kamiya:**
  - `cases` table ([L51-L67](file:///sdcard/download/project/fbi/database/schema/07_cases.sql#L51-L67)) me `status` column hi missing hai jabki `case_status_history` ([L292-L301](file:///sdcard/download/project/fbi/database/schema/07_cases.sql#L292-L301)) `open | active | on_hold | review | closed | archived` status transitions store karta hai.
  - `case_links` ([L125-L147](file:///sdcard/download/project/fbi/database/schema/07_cases.sql#L125-L147)) self-loop (`source_node_id = target_node_id`) aur alag `case_id` ke nodes ko link hone se nahi rokta; `source_node_id` aur `target_node_id` unindexed FKs hain; `link_type` par `CHECK` nahi hai.
  - `case_nodes` par `UNIQUE(case_id, user_uid)`, `attachments` par `file_type`/`size_bytes >= 0`, `local_edits.synced_to_shard` (`0/1`), `notes.pinned` (`0/1`), `case_assignments.(role_in_case, status)` checks missing hain.
  - `case_nodes.user_uid` aur `case_reviews.reviewer_id` unindexed FKs hain; `cases.updated_at` & `notes.updated_at` triggers missing hain.
- **Upgrades:** `cases` me `status` + `priority` columns aur `updated_at`/status-history sync triggers add karein; `case_links` par self-loop check, composite same-case FK, aur node indexes lagayein; `LocalDatabase.record_attachments` columns ko `attachments` se align karein.

### 9. `database/schema/08_search_audit.sql` (198 lines)
- **Kamiya:**
  - `audit_log` ([L12-L32](file:///sdcard/download/project/fbi/database/schema/08_search_audit.sql#L12-L32)) aur `audit_log_archive` ([L167-L179](file:///sdcard/download/project/fbi/database/schema/08_search_audit.sql#L167-L179)) par immutability (`BEFORE UPDATE`/`DELETE` abort) triggers ya tamper-evident hash chain nahi hai.
  - `search_history`, `saved_searches`, `activity_log`, `bookmarks`, aur `audit_log.changed_by` me `user_roles(user_id)` FK missing hai.
  - `saved_searches` me `UNIQUE(user_id, search_name)` nahi hai; `search_history.(results_count, search_time_ms)` negative ho sakte hain; `bookmarks.target_type` aur `activity_log.action` par `CHECK` nahi hai; `user_activity_sessions.ended_at >= started_at` check missing hai.
  - `search_history.query_text` sensitive search queries plaintext me store karta hai bina retention/TTL column ke.
- **Upgrades:** `audit_log` / `audit_log_archive` par immutability triggers + hash-chain columns add karein; `UNIQUE(user_id, search_name)`, non-negative `CHECK`s, `bookmarks`/`activity_log` `CHECK`s, `user_roles` FKs, aur `search_history` TTL/redaction flag lagayein.

### 10. `database/schema/09_alerts.sql` (122 lines)
- **Kamiya:**
  - `watchlist.identifier` globally `UNIQUE` ([L16](file:///sdcard/download/project/fbi/database/schema/09_alerts.sql#L16)) hai — ek hi string alag `identifier_type` ke liye ya deactivated history rakh kar dobara active entry ke roop me add nahi ho sakti.
  - `alerts` table ([L47-L73](file:///sdcard/download/project/fbi/database/schema/09_alerts.sql#L47-L73)) `alert_rules(rule_id)` se linked nahi hai (`rule_id` column missing).
  - `watchlist.(identifier_type, active)`, `alerts.(alert_type, severity, is_read)`, `alert_rules.alert_type`, aur `alert_history.(old_state, new_state)` par `CHECK` constraints missing hain; actor columns par `user_roles` FK nahi hai.
- **Upgrades:** `UNIQUE(identifier, identifier_type)` (ya `WHERE active = 1` partial unique index) lagayein; `alerts.rule_id REFERENCES alert_rules(rule_id)` + index add karein; enum/boolean `CHECK`s aur `user_roles` FKs add karein.

### 11. `database/schema/10_governance.sql` (272 lines)
- **Kamiya:**
  - `entity_tags` ([L126](file:///sdcard/download/project/fbi/database/schema/10_governance.sql#L126)) me nullable `UNIQUE(tag_id, user_uid, case_id)` bug: `user_uid` ya `case_id` `NULL` hone par duplicate tag rows allowed hain.
  - `consent_records` ([L147-L169](file:///sdcard/download/project/fbi/database/schema/10_governance.sql#L147-L169)) `22_privacy_compliance.sql` ke `processing_purposes` se linked nahi hai, aur `consent_given`/`deletion_requested` (`0/1`), `retention_days > 0`, `withdrawn_at >= consent_at` `CHECK`s missing hain.
  - `data_sources.trust_score` (`0..1`) & `source_type` par `CHECK` nahi hai; `sync_state.status` & `pending_edits >= 0` par `CHECK` aur `updated_at` trigger missing hain.
  - `schema_migrations.checksum` ([L202-L210](file:///sdcard/download/project/fbi/database/schema/10_governance.sql#L202-L210)) static dummy strings (`'sha256:core_v1'`, `'sha256:ext_v4'`) store karta hai; `schema_migration_history.migration_version` unindexed FK hai.
- **Upgrades:** `entity_tags` ke liye partial unique indexes banayein (`WHERE case_id IS NULL`, `WHERE user_uid IS NULL`, aur both non-null); `data_sources`, `consent_records`, `sync_state` me `CHECK`s aur `updated_at` trigger add karein; `build_schema.py` se real SHA-256 migration checksums generate karein; `migration_version` index karein.

### 12. `database/schema/11_views.sql` (147 lines)
- **Kamiya:**
  - `master_profile_360` ([L12-L114](file:///sdcard/download/project/fbi/database/schema/11_views.sql#L12-L114)) me `indian_user_master` ke `blood_group`, `marital_status`, `truecaller_name`, `tehsil_block`, `ration_card_no`, `telegram_user_id`, `electricity_consumer_no`, `lpg_consumer_id` columns missing hain aur normalized domain tables (`vehicles`, `bank_accounts`, `crypto_wallets`, `body_profiles`, `family_relationships`) ke counts/summaries bhi shamil nahi hain.
  - `master_profile_restricted` ([L117-L131](file:///sdcard/download/project/fbi/database/schema/11_views.sql#L117-L131)) `full_name`, `village_city`, `district`, `pincode` unmasked dikhata hai aur 4-digit mobile par bhi `'XXXXXX'` prepend karta hai.
  - `case_summary_view` ([L134-L145](file:///sdcard/download/project/fbi/database/schema/11_views.sql#L134-L145)) 4 correlated scalar subqueries use karta hai aur `case_tasks`, `evidence_chain`, ya current `case_status` nahi dikhata.
- **Upgrades:** `master_profile_360` me missing columns + domain counts add karein; `case_summary_view` ko `LEFT JOIN` aggregations + task/evidence counts se upgrade karein; `master_profile_restricted` masking ko `field_classifications` ke rules se align karein.

### 13. `database/schema/12_vehicles.sql` (94 lines)
- **Kamiya:** `chassis_no`, `engine_no`, `rto_code`, `fuel_type`, `puc_expiry` fields missing hain; ek hi `registration_no` alag `user_uid`s par active reh sakta hai; `vehicle_type`, `rc_status`, `transfer_mode`, aur `ownership_to >= ownership_from` par `CHECK` nahi hai; `vehicle_record_reviews.reviewer_id` unindexed FK hai; `vehicles.updated_at` trigger missing hai.
- **Upgrades:** Missing RC/vehicle fields (masked/hashed chassis/engine), enum/date `CHECK`s, `reviewer_id` index, aur `vehicles.updated_at` trigger add karein.

### 14. `database/schema/13_financial_intelligence.sql` (149 lines)
- **Kamiya:**
  - `bank_accounts` ([L22](file:///sdcard/download/project/fbi/database/schema/13_financial_intelligence.sql#L22)) me nullable `UNIQUE(user_uid, account_number_masked)` bug.
  - `bank_accounts.(account_type, verified)`, `upi_accounts.verified`, `upi_transactions.(mode, flag_reason, is_flagged)`, `gst_profiles.(status, turnover >= 0)`, `benami_assets.(asset_type, asset_value >= 0, mismatch_score, status)` par `CHECK` missing hain.
  - `upi_accounts.linked_account_id`, `upi_transactions.sender_uid`, `upi_transactions.receiver_uid`, `benami_assets.beneficial_owner_uid` unindexed FKs hain; `upi_transactions.reference_id` (UTR) par index/dedup aur `financial_import_batches` se `batch_id` FK missing hai; `upi_transactions` me `sender_upi_id IS NOT NULL OR receiver_upi_id IS NOT NULL` check nahi hai.
- **Upgrades:** `bank_accounts` partial unique index, missing FK & UTR indexes, `batch_id` FKs, UTR uniqueness, aur sabhi enum/boolean/score/amount `CHECK` constraints add karein.

### 15. `database/schema/14_communications.sql` (128 lines)
- **Kamiya:**
  - **Missing FK & index on `cdr_records.tower_id` ([L20](file:///sdcard/download/project/fbi/database/schema/14_communications.sql#L20)):** `tower_cells` baad me defined hai ([L73](file:///sdcard/download/project/fbi/database/schema/14_communications.sql#L73)) aur `cdr_records.tower_id` par na `FOREIGN KEY` hai na index.
  - `imei_devices` ([L67](file:///sdcard/download/project/fbi/database/schema/14_communications.sql#L67)) me nullable `UNIQUE(imei, user_uid)` bug.
  - `cdr_records.duration_sec >= 0`, `call_type`, `direction`, `sim_events.(event_type, severity)`, `tower_cells.(latitude, longitude)` par `CHECK` missing hain; duplicate CDR CSV imports rokne ka `UNIQUE` / `import_audit_id` link nahi hai.
- **Upgrades:** `tower_cells` ko `cdr_records` se pehle move karke `FOREIGN KEY(tower_id) REFERENCES tower_cells(tower_id)` + `idx_cdr_tower` add karein; `imei_devices` partial unique index, `duration_sec`/lat-lng/enum/IMEI `CHECK`s, aur CDR dedup + `import_audit_id` FK add karein.

### 16. `database/schema/15_social_digital.sql` (143 lines)
- **Kamiya:** `device_fingerprints` ([L69](file:///sdcard/download/project/fbi/database/schema/15_social_digital.sql#L69)) me nullable `UNIQUE(device_id_hash, user_uid)` bug; `email_breaches` & `darkweb_mentions` me matched `user_uid` FK link nahi hai; `username_links` me `UNIQUE(handle, platform_a, platform_b)`, `platform_a <> platform_b`, aur `confidence` (`0..1`) checks nahi hain; `followers >= 0`, `engagement >= 0`, `breach_year`, `darkweb_mentions.severity` unconstrained hain; `data_expiry_queue` `22_privacy_compliance.sql` se disconnected hai.
- **Upgrades:** `device_fingerprints` partial unique index, optional `user_uid` FKs on breach/darkweb tables, `username_links` dedup + bounds `CHECK`s, aur `retention_policies` linkage add karein.

### 17. `database/schema/16_graph_analytics.sql` (100 lines)
- **Kamiya:** Cross-shard UIDs par same-shard `indian_user_master` FK break hota hai; `predicted_links` me self-loop (`source_uid = target_uid`) aur duplicate `(source_uid, target_uid)` allowed hain aur `target_uid` unindexed FK hai; `graph_edge_history` me self-loop, `status CHECK`, aur `valid_to >= valid_from` missing hain; `community_memberships` me duplicate `(snapshot_id, community_id, user_uid)` possible hai aur `role`/`confidence` unconstrained hain; `graph_snapshots` counters (`>= 0`) par `CHECK` aur `user_roles` reviewer FKs missing hain.
- **Upgrades:** Self-loop & uniqueness constraints, `target_uid` index, `status`/`role`/`confidence`/count `CHECK`s, cross-shard `shard_id` refs, aur `user_roles` FKs add karein.

### 18. `database/schema/17_field_ops.sql` (126 lines)
- **Kamiya:** `geofences`, `geofence_hits`, `gps_pins` me lat/lng range `CHECK` (`-90..90`, `-180..180`) aur coordinate indexes missing hain; `gps_pins` me `user_uid`/`case_id` non-null check nahi hai; `geofences.active`, `distance_m >= 0`, `accuracy_m >= 0`, `severity`, `field_reports.status` par `CHECK` missing hain; `field_reports.agent_id` par `user_roles` FK aur `updated_at` trigger missing hain; `location_data_retention` `15_social_digital.sql` ke `data_expiry_queue` se duplicate hai.
- **Upgrades:** Lat/lng `CHECK`s + `(latitude, longitude)` indexes (ya SQLite R\*Tree), `field_reports.agent_id` FK + `updated_at` trigger, `gps_pins` entity check, aur unified retention queue add karein.

### 19. `database/schema/18_team_tasks.sql` (81 lines)
- **Kamiya:** `case_tasks.status` aur `priority` par `CHECK` nahi hai (jabki `task_status_history.new_status` par hai); `case_tasks.assigned_by` unindexed FK hai aur `case_tasks` me `updated_at` nahi hai; `p2p_sync_state.(direction, status, pending_edits >= 0)` unconstrained hain aur `updated_at` trigger missing hai; `sync_conflicts` me `UNIQUE(dataset, record_key, local_peer, remote_peer)` aur conflict payload JSON columns nahi hain; `task_comments.author_id`/`task_status_history.changed_by` par `user_roles` FK nahi hai.
- **Upgrades:** `case_tasks` & `p2p_sync_state` par `CHECK`s, `updated_at` + auto status-history trigger, `assigned_by` index, aur conflict payload + unique key add karein.

### 20. `database/schema/19_security_vault.sql` (87 lines)
- **Kamiya:** `tamper_events.(event_type, severity)`, `qr_share_audit.(target_type, revoked)`, `biometric_keys.status` par `CHECK` missing hain; `key_rotation_history.key_alias` `biometric_keys(key_alias)` ko FK nahi karta; `vault_timers` ek user ke liye multiple concurrent `'armed'` timers aur `expires_at <= armed_at` nahi rokta; `tamper_events` `security_incidents` (`06`) se linked nahi hai; `qr_share_audit` me `recipient_agent_id` missing hai.
- **Upgrades:** `CHECK` constraints, `key_rotation_history -> biometric_keys` FK, per-user single `'armed'` timer partial unique index, `incident_id` FK, aur `user_roles` FKs add karein.

### 21. `database/schema/20_map_geo.sql` (77 lines)
- **Kamiya:** `pincode_cache.source` ([L15](file:///sdcard/download/project/fbi/database/schema/20_map_geo.sql#L15)) `geo_data_sources(source_code)` ko reference nahi karta (`geo_data_sources` niche define hai), aur `CHECK (length(pincode) = 6)` `'abcdef'` jaisi non-digit strings allow karta hai; `pincode_cache`/`migration_trails` me lat/lng bounds check nahi hai; `geo_cache_versions` multiple `is_active = 1` versions per `(source_code, dataset_name)` allow karta hai.
- **Upgrades:** `geo_data_sources` ko upar move karke `pincode_cache.source` par FK lagayein; `pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]'` aur lat/lng `CHECK`s add karein; single-active `geo_cache_versions` partial unique index banayein.

### 22. `database/schema/21_reports.sql` (75 lines)
- **Kamiya:** Comment reports ko version-immutable kehta hai par `report_versions` ([L36-L46](file:///sdcard/download/project/fbi/database/schema/21_reports.sql#L36-L46)) me `content_json` snapshot nahi hai (sirf `intel_reports.content_json` mutable hai), aur `report_versions`/`report_access_audit` par immutability triggers missing hain; `intel_reports.generated_by` unindexed FK hai aur `report_type`/`target_type` par `CHECK` nahi hai; `dashboard_cache` me `expires_at` missing hai.
- **Upgrades:** `report_versions` me `content_json` snapshot + immutability triggers add karein; `generated_by` index, `CHECK`s, aur `dashboard_cache.expires_at` add karein.

### 23. `database/schema/22_privacy_compliance.sql` (87 lines)
- **Kamiya:** `retention_policies.data_category` par `CHECK` missing hai; `deletion_requests` aur `data_access_requests(request_type='erasure')` overlap karte hain; `consent_records` (`10`) `processing_purposes` se linked nahi hai; `deletion_requests`/`data_access_requests` ke timestamps (`verified_at >= created_at`, `executed_at >= verified_at`) aur `user_roles` FKs missing hain.
- **Upgrades:** `data_category CHECK` aur timestamp/role constraints add karein; `consent_records -> processing_purposes` FK aur unified retention/erasure workflow banayein.

### 24. `database/schema/23_evidence_chain.sql` (71 lines)
- **Kamiya:** "Immutable evidence custody" comment ke bawajood koi immutability trigger (`BEFORE UPDATE`/`DELETE`) nahi hai; `evidence_transfers` accept hone par `evidence_chain.current_custodian` auto-update nahi hota aur `from_custodian = current_custodian` verify nahi hota; `evidence_chain.user_uid` aur `attachment_id` unindexed FKs hain; `sha256_hash` format/length check (`64` hex chars) aur `user_roles` FKs missing hain.
- **Upgrades:** Immutability triggers, custody-transfer sync & guard triggers, `user_uid`/`attachment_id` indexes, 64-char hex `sha256_hash` check, `prev_entry_hash` chain, aur `user_roles` FKs add karein.

### 25. `database/schema/24_access_control.sql` (74 lines)
- **Kamiya:** Role names (`'Admin', 'Analyst', 'Viewer'`) `CHECK` me hardcoded hain (naye roles add karne ke liye schema edit zaroori); `147` tables ke liye `role_permissions` me sirf `11` seed rows hain; `permission_audit` immutable nahi hai aur `(resource_name, action_name)` par index nahi hai; `user_permission_overrides.expires_at` unindexed hai aur `granted_by`/`permission_audit.user_id` par `user_roles` FK missing hai.
- **Upgrades:** `roles` master table banayein; sabhi sensitive domains ke default permissions seed karein; `expires_at` index, `user_roles` FKs, aur `permission_audit` immutability trigger add karein.

### 26. `database/schema/25_data_quality.sql` (81 lines)
- **Kamiya:** `data_quality_issues.run_id` aur `rule_id` unindexed FKs hain; `validation_rules` sirf 4 fields cover karti hai (Aadhaar, GSTIN, DOB, UPI, Voter ID missing) aur SQLite bina custom UDF ke in PCRE regexes ko SQL me nahi chala sakta; `vehicle_data_quality` (`12`) se duplication hai; `validation_runs.issues_found` drift ho sakta hai aur `finished_at >= started_at` check nahi hai.
- **Upgrades:** `run_id` & `rule_id` index karein; `table_name` column add karke domain quality tables unify karein; Aadhaar/GSTIN/UPI/DOB rules seed karein; `finished_at >= started_at` aur `user_roles` FKs lagayein.

### 27. `database/schema/26_import_pipeline.sql` (67 lines)
- **Kamiya:** `import_batches` me `CHECK (accepted_rows + rejected_rows <= total_rows)` missing hai (`13` aur `14` me yeh check hai); `import_batches.source_code` aur `import_validation_errors.file_id` unindexed FKs hain; `import_files.file_format` me `'pdf'`/`'parquet'` missing hain; `import_processing_history.(stage, status)` par `CHECK` nahi hai; `05`/`13`/`14` ke import tables se duplication hai.
- **Upgrades:** Row-count invariant `CHECK`, missing FK indexes, `import_processing_history` `CHECK`s, `'pdf'`/`'parquet'` formats, `user_roles` FK, aur `13`/`14` imports ka `batch_id` linkage add karein.

### 28. `database/schema/27_backup_recovery.sql` (61 lines)
- **Kamiya:** `integrity_check_history.shard_id` par `1..24` range `CHECK` ya `sync_state(shard_id)` FK nahi hai; `database_health_checks` free-text `target_name` use karta hai; `backup_history.backup_path` unique nahi hai aur encryption key reference missing hai; `created_by`/`restored_by` par `user_roles` FK missing hai.
- **Upgrades:** `shard_id` FK/range check, `backup_history` key-alias & SHA-256 format checks, `user_roles` FKs, aur `checked_by`/`duration_ms` columns add karein.

### 29. `database/schema/28_online_cache.sql` (19 lines)
- **Kamiya:** `pincode_cache` (`20`) ke sath overlap karta hai; `UNIQUE(provider_id, query_value)`, `json_valid(payload_json)` check, aur LRU eviction metadata (`last_accessed_at`, `hit_count`, `status_code`) missing hain.
- **Upgrades:** `CHECK (json_valid(payload_json))`, `UNIQUE(provider_id, query_value)`, `(provider_id, query_value, expires_at)` index, aur LRU tracking fields add karein.

### 30. `database/schema/body.sql` (247 lines)
- **Kamiya:**
  - Filename `29_*.sql` numeric convention follow nahi karta.
  - Line 16 comment `is_custom` column mention karta hai par `body_part_catalog` ([L19-L27](file:///sdcard/download/project/fbi/database/schema/body.sql#L19-L27)) me `is_custom` column define hi nahi hai; common identification parts (`forehead`, `ear`, `wrist`, `finger`, `ankle`, `shoulder`) missing hain; `parent_code` unindexed FK hai.
  - `body_measurements.source_code`, `disability_records.source_code`, `medical_conditions.source_code`, `vision_dental_profile.source_code`, aur `body_photos.attachment_id` sabhi unindexed FKs hain.
  - `body_profiles.updated_at` trigger aur line 232 ke mutabik `body_change_history` auto-audit triggers missing hain; `body_photos` me `UNIQUE(user_uid, sha256_hash)` aur `sha256_hash` format check nahi hai.
- **Upgrades:** `29_body_profile.sql` rename karein; `body_part_catalog` me `is_custom` + extra anatomical parts add karein; 6 unindexed FKs par indexes banayein; `body_profiles` par `updated_at` + `body_change_history` triggers aur `body_photos` par `UNIQUE(user_uid, sha256_hash)` add karein.

---

## 4. Prioritized Implementation Roadmap

1. **P0 (Critical Bugs & Data Integrity):**
   - `00_pragmas.sql` me `PRAGMA page_size = 65536` ko `PRAGMA journal_mode = WAL` se pehle move karna.
   - `14_communications.sql` me `tower_cells` reorder karke `cdr_records.tower_id` par FK + index add karna.
   - `07_cases.sql` me `cases.status` aur `body.sql` me `body_part_catalog.is_custom` add karna.
   - `10_governance.sql` (`entity_tags`), `13_financial_intelligence.sql` (`bank_accounts`), `14_communications.sql` (`imei_devices`), `15_social_digital.sql` (`device_fingerprints`) ke nullable `UNIQUE` bugs partial unique indexes se fix karna.
   - `02`, `03`, `16`, `17` me cross-shard UIDs vs same-shard FKs ko resolve karna.
2. **P1 (Performance, Triggers & Security Hardening):**
   - `01_personal_master.sql` par missing search indexes + external-content FTS5 upgrade.
   - Sabhi **34 unindexed FKs** par indexes + `ON DELETE` rules define karna.
   - `10` tables par `updated_at` triggers aur `08_search_audit.sql` / `21_reports.sql` / `23_evidence_chain.sql` / `24_access_control.sql` par immutability triggers lagana.
   - Missing `CHECK` constraints aur `user_roles` FKs add karna.
3. **P2 (Architecture & App Alignment):**
   - Shard schema vs device-local vault schema (`fbi_local.db`) separation aur `lib/data/offline/local_database.dart` ko real typed DDL se align karna.
   - `scripts/build_schema.py` se real SHA-256 checksums `schema_migrations` me embed karna, `scripts/verify_core.py` ko Flutter repo layout ke liye update karna (`PRAGMA foreign_keys = ON` ke sath).

---

## 5. Verification Commands (After Schema Edits)

```bash
python3 scripts/build_schema.py
python3 scripts/verify_extensions.py
python3 scripts/verify_core.py
```
