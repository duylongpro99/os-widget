---
phase: 2
title: "Import SQL migration"
status: completed
priority: P1
effort: "10h"
dependencies: [1]
---

# Phase 2: Import SQL migration

## Goal

SQL functions to manage packs and to import one file atomically, with every rule of the input schema checked in SQL and returned as a list of errors, plus pgTAP tests and a down script. The same migration drops `vocab_upsert`, the writer used only by `POST /vocab/words`, so import is the only writer of pack items (owner, 2026-12-12).

## Context

- Tables, triggers, `pack_counts`, house pattern: `supabase/migrations/20261203000000_language_packs.sql` (`security invoker`, `set search_path = ''`, execute for `service_role` only).
- Rules: phase 1 "Input schema"; fixtures `crates/envelope/tests/fixtures/pack-import/`.
- `vocab_upsert(text, jsonb)`: current body in `supabase/migrations/20261203000000_language_packs.sql:250-289`, grants at `:520-524`. Its only caller is `crates/worker/src/vocab.rs:125` (`POST /vocab/words`, removed in phase 3). `vocab_tick`, `pack_word_body`, `pack_counts` and the two `pack_words` triggers do not call it and stay.
- Tests that call it: `supabase/tests/language_packs.test.sql:191-230` (the trigger rules checked through `vocab_upsert`; `plan(51)` at `:8`) and `supabase/tests/vocab_tick.test.sql` (`pg_temp.add_words` at `:57-59` seeds words through it; its own cases at `:267-312`; privilege checks at `:327-331`, `:342-346`, `:350`; `plan(69)` at `:9`).

## Files

- Create: `supabase/migrations/20261213000000_pack_import.sql`
- Create: `supabase/rollback/20261213000000_pack_import.down.sql` (drops only these functions and recreates `vocab_upsert` with its body and grants from `20261203000000_language_packs.sql`)
- Create: `supabase/tests/pack_import.test.sql`
- Modify: `supabase/tests/language_packs.test.sql`, `supabase/tests/vocab_tick.test.sql` (shared with the web-app plan's phase 2; whichever merges second rebases)

## Functions

| Function | Does |
|---|---|
| `pack_list() returns jsonb` | `[{slug, name, source_lang, target_langs, status, counts}]` |
| `pack_create(p_slug, p_name, p_source_lang, p_target_langs text[], p_sources jsonb) returns jsonb` | draft pack; duplicate slug → error `pack exists` |
| `pack_update(p_slug, p_patch jsonb) returns jsonb` | only `name`, `target_langs`, `status`, `sources`; unknown key → error |
| `pack_info(p_slug) returns jsonb` | pack row, `pack_counts`, sources |
| `pack_import(p_slug text, p_file jsonb, p_dry_run boolean) returns jsonb` | see below |

`pack_import`:

1. Check the header (format, `pack` equals `p_slug`, direction against the pack, origin, item count) and every item; collect **all** errors as `[{"path", "message"}]` (cap 200, plus `"more": n`). Any error → return `{"errors": […]}` and write nothing.
2. Classify each item by `lower(btrim(text))`: `added`, `updated` (entry or translation differs), `unchanged`. Entry built as `{word: text, kind, ipa?, pos?, audio_url?, context?, synonyms, antonyms, meanings}` with nulls and empty optional keys left out, so a re-import compares equal.
3. Unless `p_dry_run`: insert or update `pack_words` (`entry`, `origin`, `enrich_status = 'done'`, `updated_at`), then upsert `pack_word_translations` (`lang = target_lang`, `status = 'done'`, `gloss`, `meanings`, `provider = null`, `reviewed_fields = '{}'`, `error = null`). The update of `entry` runs first, so the reset trigger does not clobber the row written for `target_lang`.
4. Return `{"added", "updated", "unchanged", "other_langs_reset", "dry_run"}`; `other_langs_reset` counts translation rows of other languages that the trigger sent back to `pending`.

Serialize concurrent imports of one pack with `pg_advisory_xact_lock(hashtext(p_slug))`.

Retirement: the migration ends with `drop function public.vocab_upsert(text, jsonb);`.

## Tasks & Steps

1. [x] Write the functions; grants to `service_role` only.
2. [x] pgTAP: one case per invalid fixture (same names as the fixture files, expected path asserted); valid import counts; re-import → all `unchanged`; edit one translation → 1 `updated`, entry untouched; edit one definition → `other_langs_reset` for a pack with two targets; dry run writes nothing; idiom without `ipa` accepted and `pack_word_body` returns it.
3. [x] Drop `vocab_upsert` in the migration; the down script recreates it exactly as `20261203000000_language_packs.sql` defines it, with the same revoke/grant lines.
4. [x] Port the tests that used `vocab_upsert`, keeping every trigger assertion:
   - `language_packs.test.sql:191-230`: replace each `vocab_upsert` call with a direct `insert … on conflict (pack_id, word) do update set entry = excluded.entry` on `pack_words` (the triggers, not the function, own the "translations key stripped", "unchanged entry leaves translations alone" and "changed entry resets to pending and trims reviewed paths" rules, so the assertions stay as they are); drop the two assertions that only describe the function ("writes into the English pack", "upserting a word that waits for enrichment stores it as done"); fix `plan(n)`.
   - `vocab_tick.test.sql`: rewrite `pg_temp.add_words` (`:57-59`) to insert into `pack_words` of the English pack with `enrich_status = 'done'`; delete the `vocab_upsert` section (`:267-312`) but keep the `pack_words` check-constraint case that follows it (`:313-318`); delete its privilege checks (`:327-331`, the `vocab_upsert` half of `:342-346`, `:350`); fix `plan(n)`.
   - `pack_import.test.sql`: `has_function('public', 'vocab_upsert', …)` is false after the migration.
5. [x] Down script; apply → down → apply locally; after down, `vocab_upsert` exists again with its grants.
6. [x] `supabase test db`.

## Verification

- `supabase test db` green; `supabase db reset` applies cleanly.
- `git grep -n vocab_upsert -- supabase/tests` finds only the "function is gone" assertion.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| SQL rules drift from the envelope rules | a fixture passes one and fails the other | fixture list is shared; every fixture has a pgTAP case and a Rust case |
| Large file is slow in one transaction | dry run of 2,000 items over 5 s locally | lower the item cap; the CLI splits nothing silently |
| Old Worker still calls `vocab_upsert` between the push and the phase 6 deploy | `POST /vocab/words` answers 5xx in that window | nothing calls the route any more; phase 6 deploys the Worker right after the push |
| Live migration | — | take a backup (`docs/setup-guide.md` §6) before `supabase db push`; `migration list --linked` shows no remote-only versions |
