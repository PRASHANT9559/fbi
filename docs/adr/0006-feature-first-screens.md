# 0006 — Feature-first split of `lib/screens/`

- **Status:** Accepted
- **Context:** `lib/screens/` held 51 flat files and 15 of them exceed the
  300-line hard limit; `app.dart` imported all 51 directly. Top-level
  `controllers/models/services` style folders do not scale. Grouping by feature
  gives predictable paths for 20+ contributors.
- **Decision:** Screens now live in `lib/screens/<feature>/` (not a separate
  `lib/features/` tree). Ten groups: `core`, `records`, `graph`, `capture`,
  `insights`, `financial`, `security`, `team`, `osint`, `field`. Each folder
  holds 4–8 files and has an `index.dart` barrel as its public surface;
  `app.dart` imports only the barrels. Files are named by content, never by
  number.
- **Alternatives considered:** A plain `online/` + `offline/` split was rejected
  because ~40 screens would still sit in one folder, breaking skill §11.2.
- **Consequences:** Every move fixed imports and doc references in the same
  change; no behaviour was changed. Next step is splitting oversized screens
  into a composition screen + controller + state + `widgets/` inside their
  feature folder. See [docs/architecture/overview.md](../architecture/overview.md).
