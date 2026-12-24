---
name: enterprise-project-structure
description: How real-world professional and enterprise teams design project folder structure, module boundaries, file layout, naming, max lines per file, max files per folder, docs, config, tests, CI/CD and infra. Use this skill whenever the user asks to scaffold, create, review, refactor or reorganize a project, repo, monorepo, workspace, backend, mobile app, web app, CLI, library or microservice, or asks "folder structure kaisa hona chahiye", "project architecture", "production-ready structure", "clean architecture layout", "where should this file go", or "enterprise level setup", even if they never say the word "enterprise". Also use it before generating any multi-file project so the output looks like a real company codebase and not a tutorial demo.
---

# Enterprise Project Structure

Goal: when you create or review a project, produce a structure that a new engineer
at a real company could navigate in 10 minutes, that 20+ people could work in
without constantly conflicting, and that can grow for years without a rewrite.

A real enterprise structure is not "more folders". It is **clear boundaries,
predictable locations, and enforced dependency direction**. If a folder or file
does not earn its place, do not create it.

---

## 1. Core principles (apply these before any layout)

1. **Predictability over cleverness.** Same kind of thing lives in the same kind
   of place, across every module. A new person should guess the path correctly.
2. **Separation of concerns.** Business logic, I/O (DB, network, UI), config and
   wiring are separate. Business rules never import framework or UI code.
3. **Dependency rule.** Dependencies point inward: `UI/transport -> application
   -> domain`. Domain depends on nothing. Infrastructure implements interfaces
   that domain/application define.
4. **Organize by feature (domain) first, by layer second.** `orders/`, `billing/`,
   `auth/` at the top, layers inside each. Pure `controllers/ models/ services/`
   at the top level becomes unmaintainable past ~30 files.
5. **Small, single-purpose files and small folders.** One main concept per file.
   Hard limits on file length and on related files per folder are in section 11;
   follow them every time.
6. **Explicit public surface.** Each module exposes a small API (index/mod/barrel
   file) and hides internals. Other modules import only from that surface.
7. **Everything reproducible.** One command to set up, run, test, lint, build.
   No tribal knowledge.
8. **Config and secrets live outside code.** Environment-driven, validated at
   startup, never committed.
9. **Docs live next to code and are versioned with it.** Decisions are written
   down (ADRs), not remembered.
10. **Automate the rules.** Lint, format, dependency checks, tests and security
    scans run in CI. Structure that is not enforced decays.

---

## 2. Decide the repo strategy first

| Situation | Choose |
|---|---|
| One product, several apps/services sharing code, one team or tightly coupled teams | **Monorepo** (workspace tooling: Cargo workspace, Gradle multi-module, pnpm/Nx/Turborepo, Melos) |
| Independent services, separate teams, separate release cycles | **Polyrepo** (one repo per service) plus a shared contracts/lib repo |
| Single small deployable | **Single repo, single package**, modular inside |

Default recommendation for a solo dev or small team with several related
products: **monorepo with clear `apps/` and `packages/` split**. State the choice
and the reason in one line when you scaffold.

Also decide: **modular monolith first, microservices only when forced** (separate
scaling, separate teams, separate failure domains). Do not suggest microservices
for a project that has not outgrown a modular monolith.

---

## 3. Root of the repository

Every serious repo has these at the root (include what applies, skip what does not):

```
project-root/
├── README.md              # what it is, quickstart (<5 min), links to docs
├── LICENSE                # or proprietary notice
├── CONTRIBUTING.md        # branching, commit style, PR rules, how to test
├── CHANGELOG.md           # human-readable, keep-a-changelog style
├── SECURITY.md            # how to report vulnerabilities
├── CODEOWNERS             # who must review which paths (in .github/ or root)
├── .gitignore
├── .editorconfig          # indentation, line endings, charset
├── .env.example           # every env var documented, no real secrets
├── Makefile / justfile / Taskfile.yml   # one-command entry points
├── docs/
├── scripts/
├── .github/ (or .gitlab/)
│   ├── workflows/         # CI: lint, test, build, release
│   ├── ISSUE_TEMPLATE/
│   └── pull_request_template.md
└── (source folders, see below)
```

Rules for the root:
- Keep it **short**. Root should be scannable on one screen.
- Tool configs (lint, format, tsconfig, rustfmt, detekt, etc.) sit at root or in a
  single `config/` folder, not scattered.
- Lockfiles are committed (`Cargo.lock` for apps, `pnpm-lock.yaml`, `pubspec.lock`
  for apps, `gradle.lockfile` if used).

---

## 4. Universal internal layout

### 4.1 Monorepo skeleton

```
repo/
├── apps/                  # deployable things (each has its own entrypoint)
│   ├── api/
│   ├── worker/
│   ├── web/
│   └── mobile/
├── packages/ (or crates/, libs/)   # shared, versioned internal libraries
│   ├── domain/            # pure business types and rules
│   ├── shared-utils/
│   ├── ui-kit/
│   └── api-contracts/     # OpenAPI / protobuf / JSON schema, source of truth
├── infra/                 # Terraform / Pulumi / Helm / k8s / docker
├── tools/ or scripts/     # dev tooling, codegen, release scripts
├── docs/
└── tests/ (e2e, integration at system level)
```

### 4.2 Inside one service/app: feature-first with layers

```
src/
├── main.* / app.*         # entrypoint, only wiring: load config, build deps, start
├── config/                # typed config loading + validation
├── core/ (or common/)     # cross-cutting: errors, logging, result types, utils
├── modules/ (or features/)
│   ├── orders/
│   │   ├── domain/        # entities, value objects, business rules, repo interfaces
│   │   ├── application/   # use cases / services / commands / queries
│   │   ├── infrastructure/# DB repos, external API clients, mappers
│   │   ├── presentation/  # HTTP handlers / controllers / UI screens / DTOs
│   │   └── index.*        # public API of the module
│   ├── billing/
│   └── auth/
├── shared/ or platform/   # db connection, http client, message bus, cache adapters
└── migrations/ (or db/)   # versioned, forward-only schema changes
tests/
├── unit/                  # mirrors src/ structure
├── integration/           # real DB / real HTTP, containers
└── e2e/                   # full user flows
```

What each layer may import:

| Layer | May depend on | Must not depend on |
|---|---|---|
| domain | nothing (std lib only) | frameworks, DB, HTTP, UI |
| application | domain | infrastructure, presentation |
| infrastructure | domain, application interfaces | presentation |
| presentation | application, domain DTOs | infrastructure directly |

Do not apply full 4-layer ceremony to tiny CRUD modules. **Scale the structure to
the module's complexity**: a simple module can be `handler + service + repo` in
three files. Mention this when you simplify.

---

## 5. Stack-specific layouts

Use these when the stack is known. Adapt names, keep the ideas.

### 5.1 Rust (workspace)

```
repo/
├── Cargo.toml             # [workspace] members, shared [workspace.dependencies]
├── rust-toolchain.toml
├── rustfmt.toml
├── clippy.toml / deny.toml  # cargo-deny for licenses + advisories
├── crates/
│   ├── domain/            # pure types, no I/O
│   ├── core/              # use cases
│   ├── storage/           # sqlx / diesel repos, migrations
│   ├── api/               # axum handlers, routing, middleware
│   ├── ffi/ (or bindings/)# JNI / flutter_rust_bridge / uniffi surface, thin
│   └── cli/
├── apps/ or bins/         # thin binaries that only wire crates together
├── migrations/
└── tests/
```
- Each crate: `src/lib.rs` re-exports the public API; internals are `mod` private.
- Errors: one `error.rs` per crate using `thiserror`; binaries use `anyhow`.
- Keep FFI crate thin: convert types, call core, nothing else.

### 5.2 Android (Kotlin, multi-module)

```
repo/
├── app/                   # application module: Application class, DI graph, nav host
├── core/
│   ├── common/            # utils, result wrappers, dispatchers
│   ├── designsystem/      # theme, reusable Compose components
│   ├── network/           # Retrofit/Ktor setup
│   ├── database/          # Room
│   └── model/             # shared data classes
├── feature/
│   ├── player/
│   │   ├── api/ (optional public contracts)
│   │   └── impl/ -> ui/ (screens, viewmodels), domain/ (use cases), data/ (repos)
│   └── settings/
├── build-logic/ (convention plugins)
├── gradle/libs.versions.toml   # version catalog, single source of dependency versions
└── config/ (detekt, ktlint)
```
- One ViewModel per screen, UI state as a single immutable class, events one-way.
- Feature modules never depend on each other directly; go through `core` or `api` modules.
- Native/Rust code: `native/` or `rust/` folder with its own build script, loaded via a thin Kotlin wrapper.

### 5.3 Flutter (feature-first)

```
repo/
├── apps/ or (single app root)
├── lib/
│   ├── main.dart / bootstrap.dart
│   ├── app/               # MaterialApp, router, theme, DI setup
│   ├── core/              # errors, constants, network, storage, utils, widgets shared
│   ├── features/
│   │   ├── auth/
│   │   │   ├── data/ (datasources, models, repo impl)
│   │   │   ├── domain/ (entities, repo interfaces, usecases)
│   │   │   └── presentation/ (pages, widgets, state: bloc/riverpod)
│   │   └── profile/
│   └── l10n/
├── test/ (mirrors lib/), integration_test/
├── packages/ (Melos-managed local packages when app grows)
├── rust/ (if FFI) + flutter_rust_bridge config
└── analysis_options.yaml
```
- Generated code (freezed, json_serializable, FRB) is isolated or clearly marked; never hand-edit it.
- Secrets and API keys never in `lib/`; use build-time defines or a backend.

### 5.4 Backend (Node/TypeScript, Python, Go, Java)

Same feature-first pattern from section 4.2. Language flavours:
- **Node/TS:** `src/modules/<feature>/{controller,service,repository,dto,schema}.ts`, `src/common/`, `src/config/`.
- **Python:** `src/<package>/` layout (not flat), `pyproject.toml`, `tests/` outside src, `alembic/` for migrations.
- **Go:** `cmd/<binary>/main.go`, `internal/<feature>/...` (compiler-enforced privacy), `pkg/` only for truly public libs.
- **Java/Spring:** `com.company.product.<feature>.{api,application,domain,infrastructure}`.

### 5.5 Web frontend (Next.js / React)

```
src/
├── app/ (routes only, thin pages)
├── features/<feature>/{components,hooks,api,store,types}
├── components/ (shared, presentational UI)
├── lib/ (api client, utils, constants)
├── styles/
└── tests/ or colocated *.test.tsx
```
Pages compose features; features do not import each other's internals.

---

## 6. Data, config, secrets, environments

- **Migrations:** numbered/timestamped, forward-only, reviewed like code, never edited after merge. Seeds separate from migrations.
- **Config:** one typed config object built at startup from env + defaults, validated, fail-fast if missing. No `process.env`/`std::env` scattered through code.
- **Environments:** `dev`, `staging`, `prod` differ only by config, never by code branches.
- **Secrets:** secret manager or CI secrets; `.env` is gitignored; `.env.example` lists every key.
- **Feature flags / remote config:** read through one abstraction in `core/`, not ad hoc.

---

## 7. Docs (`docs/`)

```
docs/
├── README.md              # index
├── architecture/
│   ├── overview.md        # system context + container diagram
│   └── diagrams/          # mermaid / plantuml sources
├── adr/                   # 0001-use-postgres.md, 0002-modular-monolith.md ...
├── api/                   # OpenAPI spec, endpoint notes
├── runbooks/              # deploy, rollback, incident, backup/restore
├── onboarding.md          # clone to running app
└── product/ (optional)    # requirements, user flows
```
- **ADR format:** Title, Status, Context, Decision, Consequences. Short. One decision per file.
- Every module with non-obvious behavior gets a short `README.md` in its folder.
- Docs that are not updated rot; keep them few and link them from root README.

---

## 8. Testing layout

- Unit tests mirror source structure (or are colocated, pick one and be consistent).
- Test pyramid: many unit, fewer integration (real DB via containers), few e2e.
- Shared fixtures/factories in `tests/support/` or `testing/` module, not copied around.
- Naming: `<unit>_<behavior>_<expected>` or `should_<behavior>_when_<condition>`.
- CI must run: format check, lint, type check, unit, integration, build, dependency audit.

---

## 9. CI/CD and infra

```
.github/workflows/
├── ci.yml                 # on PR: lint, test, build
├── release.yml            # on tag: build artifacts, publish
└── security.yml           # dependency + secret scan (scheduled)
infra/
├── terraform/ (modules/, envs/{dev,staging,prod})
├── docker/ (Dockerfile per app, docker-compose.dev.yml)
└── k8s/ or helm/
```
- Dockerfiles: multi-stage, non-root user, pinned base image versions.
- Branching: trunk-based or short-lived feature branches; protected `main`; required reviews via CODEOWNERS.
- Commits: Conventional Commits so changelog and versions can be automated.
- Versioning: SemVer for libs/APIs; build number for apps.

---

## 10. Naming and file design conventions

- **Folders:** lowercase, `kebab-case` or language idiom (`snake_case` Rust/Python/Dart, `camelCase` packages in Java/Kotlin). Be consistent per repo.
- **Files:** name by what it contains, not how it is used. `order_repository`, not `helpers2`.
- **No junk drawers:** avoid `utils/`, `misc/`, `common/` growing without limit. If `utils` passes ~10 files, group by purpose (`date/`, `string/`, `crypto/`) or move code to the owning feature.
- **No deep nesting:** aim for max 4-5 levels from `src/`. Flatten when a folder has one child.
- **Suffix by role** where the language idiom uses it: `*_service`, `*_repository`, `*_controller`, `*_dto`, `*Screen`, `*ViewModel`.
- **File header order:** imports (std, third-party, internal, relative), constants, types, main logic, private helpers.
- **One export concept per file;** index/barrel files only expose the intended public API.
- **Generated files:** isolate in `generated/` or mark with a header; exclude from lint and review.
- **Interfaces next to the consumer** (domain/application define; infrastructure implements).

---

## 11. Hard limits: file size and folder grouping

These are **rules, not suggestions**. Follow them whenever you create or edit
code. Goal: any file can be understood in one read, and any change touches one
small, obvious place.

### 11.1 Max code per file

| Thing | Target (soft) | Must split (hard) |
|---|---|---|
| Any source file (Dart, Kotlin, Rust, TS, Python, Go...) | up to 200 lines | **300 lines** |
| Flutter screen / widget file | up to 150 lines | **250 lines** |
| One class / struct / impl block | up to 150 lines | 200 lines |
| One function / method | up to 30 lines | 50 lines |
| Flutter `build()` method | up to 40 lines | 60 lines |
| Test file | up to 250 lines | 400 lines |

Other limits:
- Max 5 parameters per function; beyond that, pass a small config/params object.
- Max 3 levels of nesting (if/for/match inside each other); extract a function or use early returns.
- One main concept (one screen, one class, one use case) per file.
- Flutter: do not hide UI in many `_buildSomething()` helper methods inside a giant
  State class. Extract them as **separate widget classes in their own files**.

How to count: total lines of the file, excluding generated code.

**Exempt** from line limits: generated files (`*.g.dart`, `*.freezed.dart`,
flutter_rust_bridge/uniffi output, protobuf output), localization files, pure
constant/data tables, SQL migrations, test fixtures/snapshots. Mark generated
folders clearly.

What to do at each limit:
- **At the target:** do not stop, but plan the split. Do not pile new features into this file.
- **At the hard limit:** split **before** adding the next change. Never "just add
  20 more lines" to a file already over the limit.

How to split a big file (in this order):
1. Move UI pieces / sub-views into their own widget files.
2. Move state and business logic into a controller / ViewModel / bloc / service file.
3. Move models, constants, and helpers into their own small files.
4. What remains (the screen file) only composes the parts.

### 11.2 Folder grouping rule: max 4 related files together

Related files = files that share one feature/category (same prefix or same subject,
like `analytics_*`).

- **If 4 or more related files would sit in the same folder, create a folder named
  after the group and move them all inside.** So at most 3 loose files of one group
  ever stay in the parent folder, and a folder never holds more than 4 files of one group.
- Inside the new folder, **drop the repeated prefix**, keep the role suffix
  (`_screen`, `_service`, `_repository`, `_widget`...).
- **Number-based names are banned**: `analytics_1_screen.dart`, `part2.dart`,
  `screen_final2.dart`. Name files by what they contain: `overview_screen.dart`,
  `trends_screen.dart`.
- The rule is **recursive**: if `analytics/` itself collects 4 related files
  (e.g. all chart widgets), they get their own folder `analytics/charts/`.
- When files move, fix all imports and exports **in the same change**. Do not leave a
  half-moved structure.
- Barrel/index files (`index.ts`, `mod.rs`, `analytics.dart` exporting the folder)
  and generated files do **not** count toward the 4.
- Tests mirror the source folders and follow the same rule.
- If a folder ends up with more than ~8 direct children in total (files + folders),
  regroup them under higher-level concepts instead of growing the folder.
- Do not create a folder for a group that has fewer than 4 files. No empty or
  single-file folders "for later".

Example, Flutter:

```
BEFORE (breaks the rule)               AFTER
lib/screen/                            lib/screen/
├── analytics_1_screen.dart            ├── analytics/
├── analytics_2_screen.dart            │   ├── overview_screen.dart
├── analytics_3_screen.dart            │   ├── trends_screen.dart
├── analytics_4_screen.dart            │   ├── reports_screen.dart
├── profile_screen.dart                │   └── export_screen.dart
└── settings_screen.dart               ├── profile_screen.dart
                                       └── settings_screen.dart
```

Example, one oversized screen (800 lines) split with both rules applied:

```
lib/screen/analytics/
├── analytics_screen.dart          # composition only, under 150 lines
├── analytics_controller.dart      # state + logic
├── analytics_state.dart           # immutable state class
└── widgets/                       # 4+ widgets -> own folder
    ├── summary_card.dart
    ├── trend_chart.dart
    ├── filter_bar.dart
    └── report_list.dart           # a 5th widget -> group into widgets/charts/ etc.
```

Same rule in other stacks:
- **Rust:** 4+ related modules -> `feature/` directory with `mod.rs` (or `feature.rs`) re-exporting.
- **Kotlin/Android:** 4+ related classes -> sub-package; keep module-level `feature/<name>/` split.
- **TS/React:** 4+ related components -> `components/<group>/` with an `index.ts`.

### 11.3 Procedure to follow every time you create or edit files

1. **Before editing a file:** check its current length. If the planned change would push it
   past the hard limit, split first, then make the change.
2. **Before creating a file:** list siblings in that folder. If the new file would be the 4th
   related file, create the group folder, move the existing ones, rename them
   without prefixes or numbers, fix imports, then add the new file.
3. **Name by content**, never by sequence number.
4. **Tell the user** in the reply what was split or moved, in one or two lines.
5. **Existing messy repo:** fix the area you are touching (leave it cleaner than found).
   Do not silently reorganize unrelated files. Propose a separate refactor step for the rest,
   keeping the build green at each step.

### 11.4 Project-specific overrides

These numbers are defaults. If the project or the user defines its own limits (in
`CONTRIBUTING.md`, `AGENTS.md`, lint config, or in conversation), **their numbers win**.
Keep the rule shape (file limit + group-into-folder), change only the thresholds.

---

## 12. Quality gates and ownership

- Formatter + linter configured and enforced in CI (not optional locally).
- Architecture tests where possible (ArchUnit, `cargo-deny`/module visibility, dependency-cruiser, import-linter) to block forbidden imports.
- Static analysis and dependency/license audit on every PR.
- `CODEOWNERS` maps folders to teams so the right people review.
- Observability scaffold from day one: structured logging, request IDs, metrics, health endpoint.

---

## 13. Anti-patterns to avoid (call them out when you see them)

- Flat `src/` with 50+ files; or only-by-layer folders at huge scale.
- Business logic inside controllers, widgets, or DB models.
- UI/framework imports inside domain code.
- Circular dependencies between modules.
- God files (`utils`, `manager`, `helper`, `main`) and any file past the hard limit in section 11.
- Numbered file names (`screen_1`, `part2`) and 4+ related files loose in one folder.
- Config read from random places; secrets or keys committed.
- Copy-pasted code across apps instead of a shared package.
- Over-engineering: 6 layers and 40 interfaces for a 3-screen app.
- Folders created "for later" that stay empty.
- Structure that exists only in the author's head (no README, no ADR).

---

## 14. How to apply this skill (workflow)

1. **Clarify minimal context** (only what you cannot infer): product type, stack, team size, deployables (mobile/web/api/worker), data store, scale expectations. If missing, state your assumptions in one or two lines and proceed rather than interrogating.
2. **Pick strategy:** monorepo vs polyrepo, monolith vs services, feature list for top-level modules.
3. **Scale the structure to the project.** Small/solo: lean version of sections 3-4. Team/product: add docs, CI, infra, CODEOWNERS, ADRs. Say which tier you chose.
4. **Output the tree first** (annotated with one-line comments), then explain the **why** for non-obvious choices and the **dependency rules**.
5. **Respect section 11 limits while writing code:** check file length and sibling count before every create/edit.
   **Create real files when asked to scaffold:** entrypoint, config loader, one example module end to end, one test, README, `.gitignore`, `.env.example`, CI workflow, task runner. Placeholders only where truly unknown, clearly marked `TODO`.
6. **When reviewing an existing repo:** list what is good, what violates the principles above (with paths), and a **step-by-step migration plan** that keeps the build green at every step. Never propose a big-bang rewrite.
7. **Finish with a short checklist** the user can verify (section 15).

Output style for answers: tree in a code block, short bullets for rules, tables only for comparisons. Keep explanations concise and concrete; no generic theory.

---

## 15. Final checklist

- [ ] A new developer can clone, run, and test using README alone
- [ ] Top-level folders map to apps/features, not to technical clutter
- [ ] Dependency direction is documented and enforced
- [ ] No business logic in UI/transport layers
- [ ] Config typed and validated; secrets outside repo; `.env.example` present
- [ ] Migrations versioned; schema changes reviewed
- [ ] Tests mirror structure; CI runs lint, test, build, audit
- [ ] Docs: README, architecture overview, ADRs for key decisions
- [ ] `CODEOWNERS`, PR template, contribution guide exist (team projects)
- [ ] No god files, no junk-drawer folders, no empty placeholder folders
- [ ] No file over its hard line limit (generated files excepted)
- [ ] No folder holds 4+ related files of one group; no numbered file names
- [ ] Structure is as simple as the project allows, not simpler
