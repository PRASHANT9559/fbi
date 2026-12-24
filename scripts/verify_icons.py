#!/usr/bin/env python3
"""
Stdlib-only check for the 1000 offline SVG icons in
app/src/main/assets/svg/ and the names referenced from AppIcons.kt.

Run:  python3 scripts/verify_icons.py
"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "app" / "src" / "main" / "assets" / "svg"
APPICONS = ROOT / "app" / "src" / "main" / "java" / "com" / "fbi" / "ui" / "theme" / "AppIcons.kt"


def main() -> int:
    problems = []
    files = sorted(ASSETS.glob("*.svg"))
    if not files:
        print("ERROR: no SVG assets found at", ASSETS)
        return 1

    # Ignore the standard xmlns namespace URI; only flag real external fetches.
    href_re = re.compile(
        r"(?:href|xlink:href|url\()\s*=?\s*['\"]?(?:https?:)?//",
        re.IGNORECASE,
    )
    for path in files:
        try:
            root = ET.parse(path).getroot()
        except ET.ParseError as exc:
            problems.append(f"{path.name}: invalid XML ({exc})")
            continue
        if not root.tag.lower().endswith("svg"):
            problems.append(f"{path.name}: root tag is {root.tag!r}")
        if "viewBox" not in root.attrib:
            problems.append(f"{path.name}: missing viewBox")

        raw = path.read_text(encoding="utf-8", errors="ignore")
        if href_re.search(raw):
            problems.append(f"{path.name}: contains external URL (breaks offline use)")

    # Every name in AppIcons.kt must exist as an asset.
    referenced = re.findall(r'const val \w+\s*=\s*"([^"]+\.svg)"', APPICONS.read_text(encoding="utf-8"))
    for name in referenced:
        if not (ASSETS / name).exists():
            problems.append(f"AppIcons.kt references missing asset: {name}")

    print(f"SVG assets checked:     {len(files)}")
    print(f"AppIcons references:    {len(referenced)}")
    print(f"Problems:               {len(problems)}")
    if problems:
        for line in problems[:40]:
            print(" -", line)
        if len(problems) > 40:
            print(f" ... and {len(problems) - 40} more")
        return 1
    print("\nRESULT: ALL ICONS VALID AND OFFLINE-SAFE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
