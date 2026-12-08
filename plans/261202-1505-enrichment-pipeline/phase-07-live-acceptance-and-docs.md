---
phase: 7
title: "Live acceptance and docs"
status: pending
priority: P1
effort: "7h"
dependencies: [6]
---

# Phase 7: Live acceptance and docs

## Goal

Prove criteria 6 (through the CLI), 7, 7a, 7b and 9 (through the CLI) on the live project, translate the English pack to Vietnamese for real, and document the pipeline in the existing docs.

## Context

- Docs are written in Vietnamese; `docs/architecture.md` §4.4 (pack tables, written by the schema plan), §7 security table, §8 free-plan table; `docs/setup-guide.md` §2 tokens (Keychain naming pattern `os-widget-*-token`, never print a token).
- Tokens and keys are read from Keychain inside the command that uses them; `SUPABASE_DB_URL` from the environment.

## Files

- Create: `plans/261202-1505-enrichment-pipeline/reports/acceptance.md`
- Modify: `docs/architecture.md` (new §4.5 "Pipeline làm giàu và dịch"; one row each in §7 and §8)
- Modify: `docs/setup-guide.md` (new section "Pipeline gói ngôn ngữ")

## Tasks & Steps

1. [ ] **C6 via CLI:** `pack create book-test --name "Book test" --target vi`; `pack add-book book-test <book.txt> --origin "<title>" --max 30`; `pack enrich`; `pack run` until done; `pack translate --lang vi`; `pack run` until done; `pack status` shows pending/done/failed with reasons. Re-run `add-book` (added 0), `enrich` and `translate` (total 0, no provider characters spent; `provider list` unchanged).
2. [ ] **English pack:** `pack translate english --lang vi`; let cron finish; record words, characters per provider, batches and days taken.
3. [ ] **C7:** SQL check: every `done` vi row has a non-blank gloss, `meanings` length equal to `entry.meanings`, equal example counts per meaning, `provider` not null. `grep -RniE "openai|anthropic|gemini|llm|gpt|model_type" crates/pipeline-worker crates/enrich` returns nothing.
4. [ ] **C7a drill** (config only, restored afterwards; each step recorded): lower `azure.free_chars` so the next batch does not fit → the batch goes to the next ranked provider; set every enabled row's `chars_used` to its threshold → job `waiting_quota`; move `period_start` of one row back one month → next run rolls the period and the job resumes by itself; `provider list` shows the counters. Real limit codes (403001, 456, Google daily 403) are covered by phase 4 unit tests and are not provoked live.
5. [ ] **C7b** on 10 English-pack rows: export, edit, import (`changed`), import again (`changed 0`), reset those words to `pending`, `pack run`, reviewed text kept; broken file rejected with lines.
6. [ ] **C9 via CLI:** `pack status english` and `pack status book-test` list Free Dictionary (CC BY-SA) and each provider used with its terms note (Google attribution).
7. [ ] Sender still works: the next vocab card's `items.body` contains `translations.vi` (SQL), `vocab.tick status=sent` in the main Worker log. App rendering (the full AC8 UI matrix) is checked in phase 8.
8. [ ] **[operator]** Billing check: Azure, Google (billing report and budget), DeepL usage pages show no charge; Google daily quota still 15000.
9. [ ] **[operator]** Delete or unpublish `book-test` as the owner prefers.
10. [ ] Docs §4.5: flow diagram (CLI/web → pipeline Worker → Supabase; cron; providers), tables and job states, quota rules and limit table, gloss method, CSV format, API routes, batch sizes and measured CPU; §7: `PIPELINE_ADMIN_TOKEN`, provider keys; §8: Cron Triggers 2 of 5, pipeline CPU, provider free quotas and the 95% stop. Setup guide: deploy and secrets, provider accounts (Google cap and budget), admin CLI examples, CSV editing ("save as CSV UTF-8", formula guard), turning a provider off, rotating the admin token. <!-- Updated: Red Team 2026-12-02 - docs ownership --> For applying migrations and backups, link to the schema plan's "migrations and backup" section instead of repeating it; describe only this plan's push gate (merge `main`, no remote-only versions, push only own files) and the down scripts in `supabase/rollback/`. <!-- Updated: Red Team 2026-12-02 - single writer docs --> Update §4.4 and the setup guide token table: `os-widget ingest words|book` now push word lists to the pipeline (default draft pack `inbox`); until phase 8 retires it, `POST /vocab/words` with the publish token still writes into the published English pack. Verify every claim against code and migrations.

## Verification

- `reports/acceptance.md`: one section per criterion with command transcripts (no secrets), SQL outputs, counters before/after, and the restored config values.
- `cargo test --workspace` and `supabase test db` pass on the final commit.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| Drill leaves a quota row altered | M x H | `provider list` differs from the pre-drill snapshot | snapshot rows before the drill; restore by SQL from the snapshot; check again |
| English pack translation exceeds a month of quota | L x M | `waiting_quota` before done | expected behaviour; record and continue next period |
| A real charge appears | L x H | any billing line | disable all providers, report, stop |

## Rollback

<!-- Updated: Red Team 2026-12-02 - no dump restore --> No database restore in this phase (config drills are undone from the snapshot). Unpublish a pack (`pack unpublish`) to hide it from the sender; set the English pack's vi translations back to `pending` with SQL to stop them appearing in card bodies (the sender only reads `done`). Docs edits revert with git.
