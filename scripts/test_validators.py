#!/usr/bin/env python3
"""
Stdlib-only regression tests for the regex rules in
app/src/main/java/com/fbi/ui/data/IndianValidators.kt

Run:  python3 scripts/test_validators.py
"""
import re

PATTERNS = {
    "aadhaar": r"^[1-9]\d{3}(?:[ -]?\d{4}){2}$",
    "aadhaar_masked": r"^[Xx*]{8}\d{4}$",
    "aadhaar_vid": r"^[1-9]\d{15}$",
    "pan": r"^[A-Za-z]{5}\d{4}[A-Za-z]$",
    "voter": r"^(?:[A-Za-z]{3}\d{7}|[A-Za-z0-9]{10})$",
    "dl": r"^[A-Za-z]{2}[\s-]?\d{1,2}[\s-]?[A-Za-z]{0,3}[\s-]?\d{4,11}$",
    "passport": r"^[A-Za-z]{1,2}\d{7}$",
    "ration": r"^(?=.*\d)[A-Za-z0-9]{6,20}$",
    "uan": r"^\d{12}$",
    "abha": r"^\d{14}$",
    "mobile": r"^(?:\+91[\s-]?|91[\s-]?|0)?[6-9]\d{9}$",
    "landline": r"^0\d{2,4}[\s-]?\d{6,8}$",
    "email": r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$",
    "pincode": r"^[1-9]\d{5}$",
    "upi": r"^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+$",
    "upi_list": r"^\s*$|^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+(?:\s*,\s*[A-Za-z0-9._-]+@[A-Za-z0-9.-]+)*$",
    "ifsc": r"^[A-Za-z]{4}[A-Za-z0-9]{7}$",
    "ifsc_strict": r"^[A-Za-z]{4}0[A-Za-z0-9]{6}$",
    "gstin": r"^\d{2}[A-Za-z]{5}\d{4}[A-Za-z][A-Za-z0-9]Z[A-Za-z0-9]$",
    "rc": r"^[A-Za-z]{2}[\s-]?\d{1,2}[\s-]?[A-Za-z]{1,3}[\s-]?\d{4}$",
    "instagram": r"^[A-Za-z0-9._]{1,30}$",
    "twitter": r"^@?[A-Za-z0-9_]{1,15}$",
    "telegram": r"^@?[A-Za-z0-9_]{5,32}$",
    "facebook": r"^https?://(?:www\.)?facebook\.com/[A-Za-z0-9.\-]+/?.*$",
    "linkedin": r"^https?://(?:www\.)?linkedin\.com/(?:in|pub)/[A-Za-z0-9\-]+/?.*$",
    "ipv4": r"^(25[0-5]|2[0-4]\d|1?\d?\d)(\.(25[0-5]|2[0-4]\d|1?\d?\d)){3}$",
    "imei": r"^\d{14,15}$",
    "blood": r"^(A|B|AB|O)[+-]$",
    "gender": r"^[MFO]$",
    "dob": r"^\d{4}-\d{2}-\d{2}$",
}

CASES = {
    "aadhaar": [("123456789012", True), ("1234 5678 9012", True),
                ("1234-5678-9012", True), ("023456789012", False),
                ("12345678901", False)],
    "aadhaar_masked": [("XXXXXXXX1234", True), ("X1234567890", False)],
    "aadhaar_vid": [("1234567890123456", True), ("0234567890123456", False)],
    "pan": [("ABCDE1234F", True), ("abcde1234f", True),
            ("ABCD1234F", False), ("ABCDE12345", False)],
    "voter": [("ABC1234567", True), ("ABCDEFGH12", True), ("AB1234567", False)],
    "dl": [("MH0220110012345", True), ("MH02 20110012345", True), ("XX", False)],
    "passport": [("A1234567", True), ("ZA1234567", True), ("1234567", False)],
    "ration": [("AB123456", True), ("ABCDEF", False)],
    "uan": [("123456789012", True), ("12345", False)],
    "abha": [("12345678901234", True), ("1234567890123", False)],
    "mobile": [("9876543210", True), ("+91 9876543210", True),
               ("919876543210", True), ("09876543210", True),
               ("5876543210", False), ("987654321", False)],
    "landline": [("01123456789", True), ("011-23456789", True)],
    "email": [("a.b+c@example.com", True), ("abc@example", False)],
    "pincode": [("110017", True), ("010017", False), ("11001", False)],
    "upi": [("9876543210@ybl", True), ("name@okaxis", True), ("9876543210", False)],
    "upi_list": [("9876543210@ybl, name@okaxis", True), ("9876543210@ybl,", False)],
    "ifsc": [("HDFC0001234", True), ("HDFC00012", False)],
    "ifsc_strict": [("HDFC0001234", True), ("HDFC1001234", False)],
    "gstin": [("27ABCDE1234F1Z5", True), ("27ABCDE1234F1A5", False)],
    "rc": [("UP42AB1234", True), ("MH 02 AB 1234", True), ("UP421234", False)],
    "instagram": [("rajesh.kumar_1", True), ("bad name", False)],
    "twitter": [("@rajesh_k", True), ("a" * 16, False)],
    "telegram": [("@rahul_123", True), ("abc", False)],
    "facebook": [("https://facebook.com/rajesh.kumar", True),
                 ("https://twitter.com/x", False)],
    "linkedin": [("https://www.linkedin.com/in/rajesh-kumar", True),
                 ("https://linkedin.com/in/", False)],
    "ipv4": [("192.168.1.1", True), ("999.1.1.1", False)],
    "imei": [("123456789012345", True), ("12345", False)],
    "blood": [("A+", True), ("AB-", True), ("C+", False)],
    "gender": [("M", True), ("F", True), ("O", True), ("X", False)],
    "dob": [("1995-08-15", True), ("15-08-1995", False)],
}


def main() -> int:
    failures = []
    total = 0
    for name, samples in CASES.items():
        pattern = re.compile(PATTERNS[name])
        for value, expected in samples:
            total += 1
            got = bool(pattern.match(value))
            if got != expected:
                failures.append(f"{name}: {value!r} expected={expected} got={got}")

    for name, pattern in PATTERNS.items():
        if name not in CASES:
            failures.append(f"no test cases for {name}")

    print(f"Regex rule groups: {len(PATTERNS)}")
    print(f"Cases executed:    {total}")
    if failures:
        print("\nFAILURES:")
        for line in failures:
            print(" -", line)
        return 1
    print("\nRESULT: ALL CHECKS PASSED")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
