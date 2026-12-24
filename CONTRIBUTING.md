# Contributing

## Branches and commits

- Trunk-based: short-lived branches off `main`; `main` is protected.
- Commits use **Conventional Commits**: `feat:`, `fix:`, `docs:`, `refactor:`,
  `test:`, `chore:`. This keeps `CHANGELOG.md` automated.
- One logical change per PR. Update the docs you touch in the same PR.

## One command per task

Use the [Makefile](Makefile): `make setup`, `make analyze`, `make test`,
`make build`, `make native`, `make verify`. Do not rely on tribal knowledge.

## Before you open a PR

```bash
make analyze
make test
dart format --output=none --set-exit-if-changed lib test
```

CI runs the same checks plus `flutter build apk`. A native change also needs
`cargo fmt --check` and `cargo clippy` in `rust-core/`.

## Code limits (hard)

These are rules, not suggestions. Exempt: generated code, migrations, constant
tables, test fixtures.

| Thing | Target | Must split |
|---|---|---|
| Dart/Rust source file | 200 lines | **300** |
| Flutter screen/widget file | 150 lines | **250** |
| One class | 150 lines | 200 |
| One function/method | 30 lines | 50 |
| `build()` method | 40 lines | 60 |
| Test file | 250 lines | 400 |

Also: max 5 parameters (use a params object), max 3 nesting levels, one main
concept per file.

## Folder grouping rule

If **4 or more related files** would sit in one folder, create a folder named
after the group and move them all in; drop the repeated prefix, keep the role
suffix (`_screen`, `_service`, `_repository`, `_widget`). Numbered names
(`analytics_1_screen.dart`, `part2.dart`) are banned. The rule is recursive.
Fix imports in the same change. Barrel/`index` files and generated files do not
count.

## Dependency direction

```
screens -> data -> models -> rust-core (C ABI)
```

`models/` depends on nothing; `screens/` never imports SQLite/FFI directly;
`rust-core/src/ffi.rs` is the only C-ABI surface. Architecture tests / import
checks are enforced in CI as they are added. See
[docs/architecture/overview.md](docs/architecture/overview.md).

## Truth rule (non-negotiable)

No fabricated records, scores, locations or "sample" results in real modules.
A missing library, shard or record produces an explicit error or the
`DemoDataBanner`. Every new screen must state its data source.
