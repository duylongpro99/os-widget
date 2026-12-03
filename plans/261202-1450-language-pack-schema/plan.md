---
title: "Language pack schema"
description: "Replace the global vocab_words table with language packs, pack words and per-language translations, keep today's vocab sending unchanged, and fix the data contract that the web-app and pipeline plans build on."
status: in-progress
priority: P1
effort: 10h
branch: main
tags: [feature, database, backend]
blockedBy: []
blocks: [261202-1503-multi-user-web-app, 261202-1505-enrichment-pipeline]
created: 2026-12-02
---

# Language pack schema

## Overview

Accepted contract: [brainstorm report](../reports/brainstorm-261202-1525-multi-user-language-packs.md), section
"Chia thành ba plan". Codebase facts: [scout report](../reports/scout-261202-2146-multi-user-baseline.md).

Today every word lives in one global table `vocab_words` and `vocab_tick()` sends from it. This plan moves the
words into language packs, adds a table for translations per language, and teaches the envelope crate an
optional `translations` field. It is the only shared contract between the two plans that follow, so it runs
first and alone; after it ships, the web-app plan and the pipeline plan run in parallel.

## Outcome

On the live project, the 62+ existing words sit in a published pack "English" with Vietnamese as its target
language, `vocab_tick()` still sends one card per interval exactly as before, `POST /vocab/words` and
`os-widget ingest` still store words (into the English pack), and the column ownership below is written in
`docs/architecture.md` section 4.4.

## Data contract (the reason this plan exists)

| Table | Written by | Read by |
|---|---|---|
| `language_packs` | pipeline plan (and this migration's seed row) | sender, web app |
| `pack_words` (`entry`, `enrich_status`, `enrich_error`, `origin`) | pipeline plan; `vocab_upsert` until the pipeline replaces it | sender, web app |
| `pack_words.sent_at` | today's global `vocab_tick()` only | removed by the web-app plan when sending becomes per user |
| `pack_word_translations` | pipeline plan only | sender (through `pack_word_body`), web app |
| `pack_word_body(pack_id, word)` | this plan | the sender of both today and the web-app plan |
| `pack_counts(pack_id)` | this plan | web-app admin page, pipeline status call |

Rules: `entry` never stores `translations` (stripped on every write); a changed `entry` resets that word's
translations to `pending`. The sender only reads packs with `status = 'published'`, words with `enrich_status = 'done'`, and
translations with `status = 'done'` whose language is in the pack's `target_langs`. Only the pipeline plan may
add columns to the three pack tables; the web-app plan never alters them. Each plan adds its own migration
files with its own timestamps.

## Phases

| # | Phase | Status |
|---|-------|--------|
| 1 | [Pack schema migration and SQL tests](./phase-01-pack-schema-migration.md) | Completed |
| 2 | [Envelope translations field](./phase-02-envelope-translations.md) | Completed |
| 3 | [Deploy, live check and docs](./phase-03-deploy-and-docs.md) | In progress (repo work done; live steps 1-6a pending) |

Phases 1 and 2 touch disjoint files and can run in either order; phase 3 needs both.

## Non-goals

- Per-user anything (users, devices, per-user sending, known words): web-app plan.
- Enrichment jobs, translation providers, quota, CSV export/import: pipeline plan.
- Swift decoding or rendering of `translations`: web-app plan.
- Changing PRD scope or roadmap for the multi-user direction: web-app plan, when the behaviour actually ships.

## Success Criteria

- [x] `supabase test db` passes, including new tests for the pack tables, `pack_word_body` and the migrated
      `vocab_tick`.
- [x] `cargo test --workspace` passes, including new envelope tests for `translations`.
- [ ] On live: the English pack has exactly as many words as `vocab_words` had, no `context` lost, and the
      next due cron run reports `vocab.tick status=sent` with a card that renders in the installed app.
- [ ] A database dump taken before the migration exists outside the repo.
- [x] `docs/architecture.md` 4.4 documents the pack tables and the contract table above; `docs/setup-guide.md`
      documents how migrations are applied.

## Red Team Review

### Session — 2026-12-02
Four reviewers (security, failure modes, assumptions, scope) read all three plans together. 15 accepted findings
after merging, 2 rejected (Open English WordNet and the Clerk production phase are owner decisions). Applied to
this plan:

| # | Finding | Severity | Disposition | Applied To |
|---|---------|----------|-------------|------------|
| 1 | Re-ingest through `vocab_upsert` leaves `done` translations stale; caller-supplied `translations` stored in `entry` | High | Accept | Phase 1 step 4, `pack_word_body`, tests; Phase 2 step 4 |
| 2 | `scripts/usage-report.sh` still counts the dropped `vocab_words` | High | Accept | Phase 3 Files, step 6a |
| 3 | Live push order across parallel worktrees | High | Accept | Phase 3 step 3 gate; setup-guide section owned here |
| 4 | Full-dump rollback erases other plans' state | High | Accept | Phase 1 down script; Phase 3 Rollback |
| 5 | Admin counts built twice in two plans | Medium | Accept | `pack_counts` in Phase 1 and the contract |
| 6 | Acceptance script leaves test words in the published pack | Medium | Accept | Phase 3 Files |

## Validation Log

### Session 1 — 2026-12-02
Owner answers that touch this plan: keep DeepL; support both Free Dictionary and Open English WordNet; Clerk
development instance first. None changes this plan's scope; the pipeline plan adds its own pack columns.

<!-- slug: language-pack-schema -->
