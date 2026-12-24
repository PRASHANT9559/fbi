# Security policy

## Reporting a vulnerability

This is an investigative tool handling sensitive personal data. **Do not open
a public issue** for a vulnerability. Report it privately to the maintainers
via the repository's private security advisory / directly to the owner. Include
the affected component (`lib/`, `rust-core/`, platform host), a reproduction and
the potential impact. You should receive an acknowledgement within 7 days.

## Handling secrets

- **Never commit** API keys, PINs, keystore material, shard files or
  `fbi_config.json`.
- Third-party keys go into Android Keystore / iOS Keychain through
  `flutter_secure_storage` only (`lib/data/online/api_key_store.dart`).
- Runtime config is read from one place only; see `fbi_config.example.json`.
- `.env` and real config files are gitignored; `.env.example` documents the
  contract without values.

## Data integrity

The truth rule is a security property, not a UX choice: no fabricated records,
scores, locations or results. A missing library/shard/record must fail loudly.
Screens without a real source show the `DemoDataBanner`. Never bypass this to
make a screen "look complete".

## Supported versions

Security fixes are applied to `main` and the latest released version only.
