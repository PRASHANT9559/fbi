#!/usr/bin/env python3
"""
Offline verification of the REAL core. Uses only the Python standard library.
No packages are installed and no phone-side modules are touched.

Checks:
  1. schema executes and creates FTS5 + triggers
  2. real shards are created and rows distribute by the mobile hash
  3. exact search, FTS trigram search and reverse search return real rows
  4. a query with no match returns zero rows (no fabricated fallback)
  5. graph edges come from identity_links / family_relationships
  6. every Dart FFI symbol has a matching Rust C-ABI export (and JNI parity when Kotlin bridge exists)
  7. no hardcoded fake-result markers remain in the Rust core
"""

import json
import os
import pathlib
import re
import shutil
import sqlite3
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEMA = ROOT / "database" / "database_schema.sql"
SHARDS = int(os.environ.get("FBI_VERIFY_SHARDS", "120"))
FNV_OFFSET = 1469598103934665603
FNV_PRIME = 1099511628211
failures = []


def check(name, condition, detail=""):
    status = "PASS" if condition else "FAIL"
    print(f"[{status}] {name}" + (f" — {detail}" if detail else ""))
    if not condition:
        failures.append(name)


def shard_index(mobile):
    h = FNV_OFFSET
    for byte in mobile.encode():
        h ^= byte
        h = (h * FNV_PRIME) & 0xFFFFFFFFFFFFFFFF
    return h % SHARDS


def main():
    work = pathlib.Path(tempfile.mkdtemp(prefix="fbi_verify_", dir="/tmp/opencode"))
    try:
        schema = SCHEMA.read_text(encoding="utf-8")
        conn = sqlite3.connect(":memory:")
        conn.executescript(schema)
        tables = {r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        check("schema creates 34+ tables", len(tables) >= 34, f"{len(tables)} tables")
        required_extensions = {
            "vehicles", "vehicle_ownership_history",
            "bank_accounts", "upi_accounts", "upi_transactions", "gst_profiles", "benami_assets",
            "crypto_wallets", "crypto_transactions", "crypto_exchange_accounts", "crypto_alerts",
            "cdr_records", "sim_events", "imei_devices", "tower_cells",
            "social_accounts", "social_posts", "email_breaches", "device_fingerprints",
            "darkweb_mentions", "username_links",
            "graph_snapshots", "community_memberships", "graph_edge_history", "predicted_links",
            "geofences", "geofence_hits", "gps_pins", "proximity_events", "field_reports",
            "case_tasks", "p2p_sync_state",
            "tamper_events", "vault_timers", "qr_share_audit", "biometric_keys",
            "pincode_cache", "migration_trails",
            "intel_reports", "dashboard_cache", "bookmarks",
        }
        check("domain extension tables exist", required_extensions <= tables,
              f"missing: {sorted(required_extensions - tables)}")
        check("FTS5 table + sync triggers exist",
              "records_fts" in tables and all(
                  conn.execute("SELECT count(*) FROM sqlite_master WHERE type='trigger' AND name=?", (t,)).fetchone()[0] == 1
                  for t in ("ai_master", "au_master", "ad_master")))

        paths = []
        for i in range(1, SHARDS + 1):
            path = work / f"part_{i:05d}.db"
            c = sqlite3.connect(path)
            c.executescript(schema)
            c.close()
            paths.append(path)
        check(f"{SHARDS} real shard files created", len(list(work.glob("part_*.db"))) == SHARDS)

        records = [
            ("Asha Rani", "9876543210", "ABCDE1234F", "110017", "Delhi", "Saket"),
            ("Vikram Singh", "9123456780", "QRSTU5678G", "226001", "Uttar Pradesh", "Hazratganj"),
            ("Meena Devi", "9988776655", "LMNOP9012Q", "400001", "Maharashtra", "Fort"),
        ]
        for name, mobile, pan, pin, state, city in records:
            idx = shard_index(mobile)
            c = sqlite3.connect(paths[idx])
            c.execute(
                "INSERT INTO indian_user_master"
                "(full_name, father_name, primary_mobile, pan_number, pincode, state, village_city, zstd_payload)"
                " VALUES (?,?,?,?,?,?,?,NULL)",
                (name, "Parent", mobile, pan, pin, state, city))
            c.commit()
            c.close()

        used = {shard_index(r[1]) for r in records}
        check("rows route to real shards by mobile hash", len(used) >= 2, f"shards used: {sorted(used)}")

        # Exact search across all shards (same SQL as database.rs::search_by_mobile)
        found = []
        for path in paths:
            c = sqlite3.connect(path)
            found += c.execute(
                "SELECT user_uid, full_name FROM indian_user_master WHERE primary_mobile=?1 OR alt_mobile=?1",
                ("9123456780",)).fetchall()
            c.close()
        check("exact search returns the real row", len(found) == 1 and found[0][1] == "Vikram Singh", str(found))

        # FTS trigram search through the real trigger
        fts = []
        for path in paths:
            c = sqlite3.connect(path)
            fts += c.execute(
                "SELECT m.full_name FROM records_fts JOIN indian_user_master m ON m.user_uid=records_fts.rowid"
                " WHERE records_fts MATCH ?1 ORDER BY bm25(records_fts)", ('"Meena"',)).fetchall()
            c.close()
        check("FTS search finds a real name", any("Meena" in row[0] for row in fts), str(fts))

        # Honest empty result
        none = []
        for path in paths:
            c = sqlite3.connect(path)
            none += c.execute("SELECT full_name FROM indian_user_master WHERE primary_mobile=?", ("0000000000",)).fetchall()
            c.close()
        check("unmatched query returns zero rows", none == [])

        # Reverse search
        rev = []
        for path in paths:
            c = sqlite3.connect(path)
            rev += c.execute(
                "SELECT full_name FROM indian_user_master WHERE father_name LIKE ?", ("%Parent%",)).fetchall()
            c.close()
        check("reverse search returns real rows", len(rev) == 3, str(rev))

        # Graph edges from real tables
        c = sqlite3.connect(paths[shard_index("9876543210")])
        uid = c.execute("SELECT user_uid FROM indian_user_master WHERE primary_mobile=?", ("9876543210",)).fetchone()[0]
        c.execute("INSERT INTO identity_links(canonical_uid, duplicate_uid, match_method, status) VALUES(?,?,?, 'confirmed')",
                  (uid, uid + 1000000, "mobile"))
        c.commit()
        neighbors = c.execute(
            "SELECT duplicate_uid, match_method FROM identity_links WHERE canonical_uid=? AND status='confirmed'", (uid,)).fetchall()
        c.close()
        check("graph neighbor comes from identity_links", neighbors == [(uid + 1000000, "mobile")], str(neighbors))

        # C-ABI parity between the Dart FFI bridge and Rust exports
        ffi = (ROOT / "rust-core/src/ffi.rs").read_text()
        dart_ffi = (ROOT / "lib/data/offline/rust_bridge_ffi.dart").read_text()
        dart_symbols = set(re.findall(r"_lookup<[^>]+>\(\s*'([^']+)'", dart_ffi))
        ffi_symbols = set(re.findall(r'pub extern "C" fn (\w+)', ffi))
        check("all Dart FFI symbols exist in Rust C ABI", dart_symbols <= ffi_symbols,
              f"missing: {sorted(dart_symbols - ffi_symbols)}")

        # JNI parity when the legacy Kotlin bridge is present
        rust = (ROOT / "rust-core/src/lib.rs").read_text()
        kotlin_path = ROOT / "android/app/src/main/java/com/fbi/ui/bridge/RustBridge.kt"
        if kotlin_path.exists():
            kotlin = kotlin_path.read_text()
            rust_symbols = set(re.findall(r"Java_com_fbi_ui_bridge_RustBridge_\w+", rust))
            kotlin_symbols = {"Java_com_fbi_ui_bridge_RustBridge_" + m for m in re.findall(r"external fun (\w+)\(", kotlin)}
            check("all Kotlin externs have a Rust JNI symbol", kotlin_symbols <= rust_symbols,
                  f"missing: {sorted(kotlin_symbols - rust_symbols)}")
        else:
            print("[SKIP] Kotlin bridge not present; C-ABI parity checked instead")

        # No fake-result markers in the Rust core
        core = "".join(p.read_text() for p in (ROOT / "rust-core/src").glob("*.rs"))
        markers = ["Simulated shard query", "response_time_ms\": 12", "Graceful tactical fallback",
                   "Rajesh Kumar", "FBI_TACTICAL_AIR_GAPPED", "8523=", "Simulate finding linked nodes"]
        present = [m for m in markers if m in core]
        check("no fake-result markers in Rust core", not present, str(present))

        print("\nRESULT:", "ALL CHECKS PASSED" if not failures else f"{len(failures)} CHECK(S) FAILED")
        return 1 if failures else 0
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
