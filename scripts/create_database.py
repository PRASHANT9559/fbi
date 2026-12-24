#!/usr/bin/env python3
"""
FBI Intelligence App — Database Initialization Script
Creates SQLite shard files with hybrid schema:
  - Fixed indexed columns for fast exact search
  - ZSTD compressed JSON payload for flexible fields
  - FTS5 trigram virtual table for fuzzy/cross-field search
"""

import argparse
import sqlite3
import os
import sys
import json
from pathlib import Path

try:
    import zstandard as zstd
except ImportError:  # zstd payloads are only needed when importing real records
    zstd = None

# Configuration — the shard count is never fixed in code. Override with
# `--shards N` or FBI_SHARD_COUNT; the real dataset can use any count (e.g. 120).
DEFAULT_SHARD_COUNT = int(os.environ.get("FBI_SHARD_COUNT", "120"))
DEFAULT_SHARD_DIR = os.environ.get("FBI_SHARD_DIR", "./shards")
SCHEMA_FILE = Path(__file__).resolve().parent.parent / "database" / "database_schema.sql"


def read_schema(schema_path: str) -> str:
    """Read SQL schema from file."""
    with open(schema_path, "r", encoding="utf-8") as f:
        return f.read()


def create_shard(shard_index: int, schema_sql: str, shard_dir: str) -> str:
    """
    Create a single SQLite shard file.

    Args:
        shard_index: 1-based shard number
        schema_sql: SQL schema string
        shard_dir: directory that receives the shard file

    Returns:
        Path to created shard file
    """
    shard_name = f"part_{shard_index:05d}.db"
    shard_path = os.path.join(shard_dir, shard_name)

    if os.path.exists(shard_path):
        print(f"[SKIP] {shard_name} already exists")
        return shard_path

    print(f"[CREATE] {shard_name} ...")

    conn = sqlite3.connect(shard_path)
    conn.execute("PRAGMA page_size = 65536")
    conn.execute("PRAGMA journal_mode = WAL")
    conn.execute("PRAGMA synchronous = NORMAL")
    conn.execute("PRAGMA cache_size = -64000")
    conn.execute("PRAGMA temp_store = MEMORY")
    conn.execute("PRAGMA busy_timeout = 5000")
    conn.execute("PRAGMA journal_size_limit = 67108864")
    conn.execute("PRAGMA foreign_keys = ON")

    # Execute schema
    conn.executescript(schema_sql)
    conn.commit()
    conn.close()

    size_mb = os.path.getsize(shard_path) / (1024 * 1024)
    print(f"[DONE] {shard_name} ({size_mb:.2f} MB)")
    return shard_path


def compress_payload(data: dict) -> bytes:
    """
    Compress flexible JSON payload with ZSTD.
    Used for storing variable fields (social media, financial, etc.)
    """
    json_bytes = json.dumps(data, ensure_ascii=False).encode("utf-8")
    if zstd is None:
        # Schema-only shards do not need payload compression. Make the
        # limitation explicit instead of failing at import time.
        print("[WARNING] zstandard is not installed — payload stored uncompressed")
        return json_bytes
    cctx = zstd.ZstdCompressor(level=3)
    return cctx.compress(json_bytes)


def decompress_payload(compressed: bytes) -> dict:
    """Decompress ZSTD payload back to dict."""
    dctx = zstd.ZstdDecompressor()
    json_bytes = dctx.decompress(compressed)
    return json.loads(json_bytes)


def insert_sample_record(shard_path: str, record: dict) -> int:
    """
    Insert a sample Indian citizen record into a shard.
    Splits data between fixed columns and zstd_payload.
    """
    conn = sqlite3.connect(shard_path)

    # Fixed columns
    fixed_fields = {
        "full_name": record.get("full_name"),
        "father_name": record.get("father_name"),
        "primary_mobile": record.get("primary_mobile"),
        "pan_number": record.get("pan_number"),
        "pincode": record.get("pincode"),
        "state": record.get("state"),
        "village_city": record.get("village_city"),
    }

    # Flexible payload (everything else)
    payload = {k: v for k, v in record.items() if k not in fixed_fields and v is not None}
    compressed_payload = compress_payload(payload)

    columns = ", ".join(fixed_fields.keys()) + ", zstd_payload"
    placeholders = ", ".join(["?"] * (len(fixed_fields) + 1))
    values = list(fixed_fields.values()) + [compressed_payload]

    cursor = conn.execute(
        f"INSERT INTO indian_user_master ({columns}) VALUES ({placeholders})",
        values
    )
    row_id = cursor.lastrowid

    # Note: FTS5 indexing is handled automatically by the ai_master trigger in database_schema.sql
    conn.commit()
    conn.close()
    return row_id


def rebuild_fts_index(shard_path: str) -> int:
    """
    Backfill any rows in indian_user_master that are not yet indexed in the
    contentless FTS5 table `records_fts` (e.g., after bulk imports with
    disabled triggers or legacy schema upgrades).
    """
    conn = sqlite3.connect(shard_path)
    try:
        sql = """
            INSERT INTO records_fts(rowid, search_text)
            SELECT
                m.user_uid,
                COALESCE(m.full_name, '') || ' ' ||
                COALESCE(m.father_name, '') || ' ' ||
                COALESCE(m.mother_name, '') || ' ' ||
                COALESCE(m.spouse_name, '') || ' ' ||
                COALESCE(m.primary_mobile, '') || ' ' ||
                COALESCE(m.alt_mobile, '') || ' ' ||
                COALESCE(m.whatsapp_number, '') || ' ' ||
                COALESCE(m.truecaller_name, '') || ' ' ||
                COALESCE(m.primary_email, '') || ' ' ||
                COALESCE(m.alt_email, '') || ' ' ||
                COALESCE(m.street_locality, '') || ' ' ||
                COALESCE(m.village_city, '') || ' ' ||
                COALESCE(m.district, '') || ' ' ||
                COALESCE(m.state, '') || ' ' ||
                COALESCE(m.pincode, '') || ' ' ||
                COALESCE(m.pan_number, '') || ' ' ||
                COALESCE(m.aadhaar_id, '') || ' ' ||
                COALESCE(m.passport_no, '') || ' ' ||
                COALESCE(m.ration_card_no, '') || ' ' ||
                COALESCE(m.uan_epfo_no, '') || ' ' ||
                COALESCE(m.abha_health_id, '') || ' ' ||
                COALESCE(m.instagram_id, '') || ' ' ||
                COALESCE(m.facebook_url, '') || ' ' ||
                COALESCE(m.twitter_x_handle, '') || ' ' ||
                COALESCE(m.linkedin_url, '') || ' ' ||
                COALESCE(m.telegram_username, '') || ' ' ||
                COALESCE(m.voter_epic_no, '') || ' ' ||
                COALESCE(m.driving_license_no, '') || ' ' ||
                COALESCE(m.vehicle_rc_numbers, '') || ' ' ||
                COALESCE(m.upi_handles, '') || ' ' ||
                COALESCE(m.bank_name, '') || ' ' ||
                COALESCE(m.ifsc_code, '') || ' ' ||
                COALESCE(m.gstin_number, '') || ' ' ||
                COALESCE(m.company_organization, '') || ' ' ||
                COALESCE(m.device_model, '') || ' ' ||
                COALESCE(m.last_known_ip, '')
            FROM indian_user_master m
            WHERE m.user_uid NOT IN (SELECT rowid FROM records_fts)
        """
        cur = conn.execute(sql)
        inserted = cur.rowcount if cur.rowcount is not None and cur.rowcount >= 0 else 0
        conn.commit()
        return inserted
    finally:
        conn.close()


def verify_shard(shard_path: str) -> dict:
    """Verify shard integrity and return stats."""
    conn = sqlite3.connect(shard_path)
    cursor = conn.execute("SELECT COUNT(*) FROM indian_user_master")
    row_count = cursor.fetchone()[0]

    cursor = conn.execute("SELECT COUNT(*) FROM records_fts")
    fts_count = cursor.fetchone()[0]

    size_mb = os.path.getsize(shard_path) / (1024 * 1024)
    conn.close()

    return {
        "path": shard_path,
        "size_mb": round(size_mb, 2),
        "rows": row_count,
        "fts_entries": fts_count
    }


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Create empty SQLite shard files with the full schema."
    )
    parser.add_argument(
        "--shards",
        type=int,
        default=DEFAULT_SHARD_COUNT,
        help="number of shard files to create (default: %(default)s)",
    )
    parser.add_argument(
        "--dir",
        default=DEFAULT_SHARD_DIR,
        help="output shard directory (default: %(default)s)",
    )
    args = parser.parse_args(argv)
    shard_count = args.shards
    shard_dir = args.dir
    if shard_count < 1:
        print("[ERROR] --shards must be at least 1")
        sys.exit(1)
    os.makedirs(shard_dir, exist_ok=True)

    print("=" * 60)
    print("FBI Intelligence App — Database Initialization")
    print("=" * 60)

    # Read schema (generated from database/schema/*.sql by build_schema.py)
    if not SCHEMA_FILE.exists():
        print(f"[ERROR] Schema file not found: {SCHEMA_FILE}")
        print("Run: python3 scripts/build_schema.py")
        sys.exit(1)

    schema_sql = read_schema(SCHEMA_FILE)

    # Create the requested number of shards
    created_shards = []
    for i in range(1, shard_count + 1):
        path = create_shard(i, schema_sql, shard_dir)
        created_shards.append(path)

    # Verify all shards
    print("\n" + "=" * 60)
    print("Shard Verification")
    print("=" * 60)

    total_rows = 0
    total_size_mb = 0

    for shard_path in created_shards:
        stats = verify_shard(shard_path)
        total_rows += stats["rows"]
        total_size_mb += stats["size_mb"]
        print(
            f"  {os.path.basename(stats['path'])}: "
            f"{stats['rows']} rows, {stats['size_mb']} MB, "
            f"{stats['fts_entries']} FTS entries"
        )

    print("=" * 60)
    print(f"Total Shards: {shard_count}")
    print(f"Total Rows: {total_rows:,}")
    print(f"Total Size: {total_size_mb:.2f} MB")
    print("=" * 60)
    if total_rows == 0:
        print("[OK] Empty shards created (schema only) — NO citizen records loaded.")
        print("     Import the real dataset shards before using the app core.")
    else:
        print("[SUCCESS] Database shards created and records loaded.")
    print(f"Location: {os.path.abspath(shard_dir)}/")
    print("\nNext steps:")
    print("  1. Copy shards to USB-C SSD or SD card")
    print("  2. Update app config with SSD/SD path")
    print("  3. Build Rust engine (cargo ndk build --release)")
    print("  4. Build Android APK (./gradlew assembleRelease)")


if __name__ == "__main__":
    main()