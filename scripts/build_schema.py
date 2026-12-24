#!/usr/bin/env python3
"""Regenerate database/database_schema.sql from the split domain files.

The split files under database/schema/ are the source of truth. They are
concatenated in filename order because foreign keys and seed data depend on
that order (e.g. user_roles before case_assignments, relation_types seeds
before reciprocal updates).
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMA_DIR = ROOT / "database" / "schema"
OUTPUT = ROOT / "database" / "database_schema.sql"

HEADER = """-- ============================================================================
-- FBI Intelligence App — Database Schema (GENERATED — DO NOT EDIT BY HAND)
-- Source of truth: database/schema/*.sql
-- Regenerate with: python3 scripts/build_schema.py
-- ============================================================================
--
-- Order matters: pragmas -> personal master -> relationships -> identity ->
-- social -> finance -> team/security -> cases -> search/audit -> alerts ->
-- governance -> views -> 29_body_profile.sql (physical profile).
--
"""


def main() -> None:
    parts = sorted(SCHEMA_DIR.glob("*.sql"))
    if not parts:
        raise SystemExit(f"No SQL files found in {SCHEMA_DIR}")

    chunks = [HEADER]
    for part in parts:
        chunks.append(f"\n-- ===== {part.name} =====\n")
        chunks.append(part.read_text(encoding="utf-8").strip())
        chunks.append("\n")
    OUTPUT.write_text("".join(chunks).rstrip() + "\n", encoding="utf-8")
    print(f"Wrote {OUTPUT.relative_to(ROOT)} from {len(parts)} files:")
    for part in parts:
        print(f"  {part.name}")


if __name__ == "__main__":
    main()
