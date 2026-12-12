---
phase: 2
title: "Import SQL migration"
status: pending
priority: P1
effort: "9h"
dependencies: [1]
---

# Phase 2: Import SQL migration

## Goal

SQL functions to manage packs and to import one file atomically, with every rule of the input schema checked in SQL and returned as a list of errors, plus pgTAP tests and a down script.

## Context

- Tables, triggers, `pack_counts`, house pattern: `supabase/migrations/20261203000000_language_packs.sql` (`security invoker`, `set search_path = ''`, execute for `service_role` only).
- Rules: phase 1 "Input schema"; fixtures `crates/envelope/tests/fixtures/pack-import/`.

## Files

- Create: `supabase/migrations/20261213000000_pack_import.sql`
- Create: `supabase/rollback/20261213000000_pack_import.down.sql` (drops only these functions)
- Create: `supabase/tests/pack_import.test.sql`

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

## Tasks & Steps

1. [ ] Write the functions; grants to `service_role` only.
2. [ ] pgTAP: one case per invalid fixture (same names as the fixture files, expected path asserted); valid import counts; re-import → all `unchanged`; edit one translation → 1 `updated`, entry untouched; edit one definition → `other_langs_reset` for a pack with two targets; dry run writes nothing; idiom without `ipa` accepted and `pack_word_body` returns it.
3. [ ] Down script; apply → down → apply locally.
4. [ ] `supabase test db`.

## Verification

- `supabase test db` green; `supabase db reset` applies cleanly.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| SQL rules drift from the envelope rules | a fixture passes one and fails the other | fixture list is shared; every fixture has a pgTAP case and a Rust case |
| Large file is slow in one transaction | dry run of 2,000 items over 5 s locally | lower the item cap; the CLI splits nothing silently |
| Live migration | — | take a backup (`docs/setup-guide.md` §6) before `supabase db push`; `migration list --linked` shows no remote-only versions |
