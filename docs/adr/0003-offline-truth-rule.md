# 0003 — Offline-first truth rule; no fabricated data

- **Status:** Accepted
- **Context:** An investigative tool must not present invented records, scores,
  locations or "sample" results as intelligence — that is an evidence-integrity
  and safety issue.
- **Decision:** Core screens (search, dossier, graph, record edit) are backed by
  real shards. A missing library, shard or record yields `DATA UNAVAILABLE`.
  Every screen without a real source is marked with `DemoDataBanner`.
- **Consequences:** Screens cannot quietly fabricate data to "look complete".
  Every new screen must declare its data source; CI/review enforces this by
  convention and the PR checklist.
