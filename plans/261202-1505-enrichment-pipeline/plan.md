---
title: "Enrichment and translation pipeline"
description: "A separate pipeline Worker that enriches pack words (Free Dictionary or Open English WordNet) and pre-translates gloss, definitions and examples by rotating three free MT tiers without ever billing, driven by an admin CLI and later by web admin pages."
status: pending
priority: P1
effort: 84h
branch: main
tags: [feature, backend, database, cli, pipeline]
blockedBy: [261202-1450-language-pack-schema]
blocks: []
created: 2026-12-02
---

# Enrichment and translation pipeline

## Overview

Plan 2b of 3. Accepted contract: [brainstorm](../reports/brainstorm-261202-1525-multi-user-language-packs.md) (criteria 6, 7, 7a, 7b, 9, and the end-to-end check of 8). Data contract: [schema plan](../261202-1450-language-pack-schema/plan.md). Facts: [scout](../reports/scout-261202-2146-multi-user-baseline.md), [provider research](../reports/researcher-261202-2146-translation-providers.md). This plan owns writes to `language_packs`, `pack_words` (`entry`, `enrich_status`, `enrich_error`, `origin`) and `pack_word_translations`, and may add columns to those three tables in its own migrations.

## Outcome

The admin creates a pack, adds words from a file or a book, enriches them (Free Dictionary in a Worker, or WordNet offline in the CLI), translates them to Vietnamese, reviews translations by CSV and publishes, all from `os-widget pack …`; later the same from web admin pages (CSV import stays in the CLI). No step calls an LLM, no provider ever bills, and a Vietnamese card shows in the installed app.

## Decisions (owner, not re-opened)

- No LLM. Translations are pre-computed into the pack dataset, never at send or display time. Targets per pack; Vietnamese first. Gloss, every definition and every example are translated.
- Three free tiers rotate: Azure Translator F0 (primary; gloss source via Dictionary Lookup + `includeAlignment`), Google Translation Basic v2 (API key; **operator sets a per-day character quota** so it can never bill), DeepL API Free.
- **DeepL kept by owner decision despite the risk** (re-confirmed 2026-12-02): its terms (§8.1.1 f) forbid building bilingual dictionaries, the free plan may store submitted text (§3.3.2), and Vietnamese runs on models DeepL markets as LLM-based. Every provider is enabled or disabled by one row in `translation_quota` (no deploy), so DeepL can be dropped instantly.
- Never charge: own per-provider monthly counter, reserved before each call (Azure `X-metered-usage` reconciles), stop at 95% of the free quota; Azure 403001, DeepL 456, Google daily-limit 403 mark the provider exhausted until its period resets; 429 retries next run; all exhausted → job `waiting_quota`, resumes by itself.
- One provider translates a whole word; the provider is stored per translation. Context-based gloss; the method is chosen by the phase 1 spike (owner grades 20 words by eye).
- Sources: Free Dictionary API (CC BY-SA, enriched in the Worker) and Open English WordNet (CC BY 4.0, enriched offline by the CLI, top 3 senses by a stated rule); **both stay** (owner, 2026-12-02: "Hỗ trợ cả hai"). Source chosen per pack, stored per word; licences on `language_packs.sources` and shown (criterion 9). The existing words keep Free Dictionary.
- Review by CSV, one row per field; import writes only changed rows, marks them in `reviewed_fields`; re-translation never overwrites reviewed fields; any malformed row rejects the whole file with line numbers.
- <!-- Updated: Red Team 2026-12-02 - web CSV scope --> **Web admin (owner, validation):** CSV **export** is offered on the web (download); **import stays CLI-only** (one parser). The provider enable/disable toggle is on the web.
- Separate Worker `os-widget-pipeline` (crate `crates/pipeline-worker`, own Cron Trigger, 2 of 5 used) talking only to Supabase (service role) and providers; jobs in `pipeline_jobs`, quota in `translation_quota`; batches sized for 10 ms CPU and 50 subrequests; idempotent per word and language; "run next batch now" call. Admin token `PIPELINE_ADMIN_TOKEN`.
- <!-- Updated: Red Team 2026-12-02 - single writer, DRY reasons --> **Planner:** the pure Free Dictionary mapping and the audio acceptance rule move into the approved crate `crates/enrich`, shared by the CLI and the pipeline Worker. The ~70-line PostgREST helper is duplicated from `crates/worker/src/supabase.rs` because `crates/worker` is owned by the web-app plan running in parallel. The Worker never parses bulk data (CSV export built in SQL and streamed; the CLI parses CSV and SQL validates it in one transaction). **One writer into packs:** phase 5 re-targets `os-widget ingest words|book` at the pipeline (default a draft pack); phase 8 retires `POST /vocab/words` and `vocab_upsert`; until then the docs say the publish token writes into the English pack.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [Gloss spike and provider accounts](./phase-01-gloss-spike-and-provider-accounts.md) | Pending | none (starts now) |
| 2 | [Pipeline schema migration](./phase-02-pipeline-schema-migration.md) | Pending | schema plan done |
| 3 | [Pipeline Worker and Free Dictionary enrichment](./phase-03-pipeline-worker-and-enrichment.md) | Pending | 2 |
| 4 | [Translation providers and quota rotation](./phase-04-translation-providers-and-rotation.md) | Pending | 1, 3 |
| 5 | [Admin CLI and WordNet enrichment](./phase-05-admin-cli-and-wordnet.md) | Pending | 3 |
| 6 | [CSV review export and import](./phase-06-csv-review.md) | Pending | 4, 5 |
| 7 | [Live acceptance and docs](./phase-07-live-acceptance-and-docs.md) | Pending | 6 |
| 8 | [Web admin pages and end-to-end check](./phase-08-web-admin-and-end-to-end.md) | Pending | 7 + web-app plan done |

Phases 4 and 5 own disjoint files (`crates/pipeline-worker/src/translate/**` vs `crates/cli/**`, `scripts/acceptance-vocab.sh`) and run in parallel. Only phase 8 waits for the multi-user web app plan (`261202-1503-multi-user-web-app`).

## Cross-plan dependencies

- From the schema plan: the three pack tables, `pack_word_body` (with optional `provider` per language), the English pack seed, `envelope` translation types, <!-- Updated: Red Team 2026-12-02 - shared counts --> the shared `pack_counts(pack_id)` (used by `pipeline_status` and the web admin page), and `vocab_upsert` stripping `translations` and resetting that word's translation rows to `pending` when `entry` changes.
- To the web-app plan: reads `language_packs.sources` for licences and shows "Dịch bởi Google" when `provider` is `google`; never alters pack tables; keeps only unit tests and one smoke card for AC8 (the full UI matrix is phase 8 here).
- <!-- Updated: Red Team 2026-12-02 - migration order --> Migrations: before every live push, merge `main`, require `supabase migration list --linked` to show no remote-only versions, and never push another plan's migration; when the web app's `20261204*` went live first, rehearse that live order locally. Rollback is per-migration down scripts touching only this plan's objects (`supabase/rollback/`); a full dump restore is the last resort.
- Docs: the "migrations and backup" section of `docs/setup-guide.md` belongs to the schema plan; this plan links to it.
- File ownership: `crates/pipeline-worker/**`, `crates/enrich/**`, `crates/cli/**`, `scripts/acceptance-vocab.sh` (ingest checks only; the web-app plan edits its settings-based criteria 4 and 5 in parallel, so whichever plan merges second rebases on the other), migrations `20261205000001_pipeline.sql`, `20261205000002_translation_review.sql`, `20261205000003_retire_vocab_upsert.sql`, `supabase/rollback/2026120500000*`, `supabase/tests/pipeline*.test.sql`, the workspace `members` line; own sections in `docs/architecture.md` and `docs/setup-guide.md`. `crates/worker/**`, `web/**` and `supabase/tests/vocab_tick.test.sql` (its `vocab_upsert` cases) only in phase 8.

## Extension trace

- **Second target language (ja):** stable: tables, jobs, quota, CSV format, API, CLI. Changes: `target_langs` gets `ja`, `pack translate --lang ja`; spike-style gloss check for ja; Azure alignment index unit must be re-tested if a non-BMP script appears. Each extra language divides monthly capacity (~4,700 words/month across Azure + Google).
- **Second source language:** stable: job model, translation step, CSV, quota. Changes: a new enrich source value and adapter (Worker or CLI), `source_lang` on the pack, provider `from=` parameter taken from the pack, book extraction stop-words per language.

## Non-goals

Selling packs or payments; LLM anywhere; translating at send/display time; non-English source data in this round; CSV import on the web; per-user sending or app rendering of translations (web-app plan); Tatoeba examples.

## Success Criteria

- [ ] C6 (CLI in phase 7, web in phase 8): create pack, add words, enrich, translate to vi; status shows pending/done/failed with reasons; re-runs create no duplicates and re-translate nothing.
- [ ] C7: every translated word has vi gloss, all definitions and all examples; provider stored; no LLM call in code.
- [ ] C7a: threshold or limit error switches provider without losing words; all exhausted → `waiting_quota` → resumes; counters visible.
- [ ] C7b: CSV round trip updates only changed rows as reviewed; re-translate keeps them; a malformed file writes nothing and names line numbers.
- [ ] C9: pack status (CLI) and pack page (web) list sources and providers with licences.
- [ ] C8 end-to-end: with `translation_lang` vi, a card shows Vietnamese in popup and widget (full matrix in phase 8).
- [ ] `cargo test --workspace` and `supabase test db` pass; no provider invoice line ever appears; no Worker invocation ends `exceededCpu`.

## Red Team Review

Session 2026-12-02. All accepted findings applied (owner approved).

| # | Finding | Severity | Disposition | Applied to |
|---|---|---|---|---|
| 1 | Two writers into `pack_words` (ingest → `vocab_upsert`), stale translations, private book text in the shared pack | High | Accepted | plan, phases 2, 5, 7, 8; schema plan (`vocab_upsert`) |
| 2 | Race between translate apply and a changed word; missing translation rows during an active job | High | Accepted | phases 2, 4 |
| 3 | Migration ordering across parallel worktrees | High | Accepted | plan, phases 3, 6, 8 |
| 4 | Full-dump rollback would erase the other plan's data and reset quota | High | Accepted | plan, phases 2, 3, 6, 7, 8 |
| 5 | CPU gate below the measured baseline | High | Accepted | phases 3, 4, 5 |
| 6 | Subrequest budget ignored reserve/adjust RPCs | Medium | Accepted | phases 3, 4 |
| 7 | Claim and quota concurrency | Medium | Accepted | phases 2, 4 |
| 8 | Duplicate `context` storage | Medium | Accepted | phases 2, 5 |
| 9 | Admin proxy path, tests and secret rotation | Medium | Accepted | phase 8 |
| 10 | CSV formula injection | Medium | Accepted | phase 6 |
| 11 | DRY: private helpers, audio rule, stated duplication reason | Medium | Accepted | plan, phases 3, 5 |
| 12 | Status counts duplicated | Medium | Accepted | plan, phase 2 |
| 13 | Duplicate docs and acceptance ownership | Medium | Accepted | plan, phases 7, 8 |

## Unresolved questions

1. Azure F0 and DeepL period reset day (calendar month or signup anniversary): recorded by the operator in phase 1.
