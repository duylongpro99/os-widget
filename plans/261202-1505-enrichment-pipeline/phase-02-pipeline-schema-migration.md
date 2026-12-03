---
phase: 2
title: "Pipeline schema migration"
status: pending
priority: P1
effort: "12h"
dependencies: []
---

# Phase 2: Pipeline schema migration

## Goal

One additive migration holding every table, column and SQL function the pipeline needs (jobs, quota, word claims, result writes, status, licences), covered by pgTAP, plus a down script that removes only these objects. Starts only after the schema plan's migration `20261203000000_language_packs.sql` is live.

## Context

- Pack tables and rules: `plans/261202-1450-language-pack-schema/phase-01-pack-schema-migration.md` "Schema" (`language_packs.sources`, `pack_words.entry/origin/enrich_status/enrich_error/updated_at`, `pack_word_translations.gloss/meanings/provider/reviewed_fields/status`), and its shared `pack_counts(pack_id)` and `vocab_upsert` reset rule.
- House pattern (`supabase/migrations/20261124000000_vocab.sql:52-83`, grants at `:278-283`): `security invoker`, `set search_path = ''`, execute for `service_role` only; tables revoke all from `anon, authenticated`, RLS on, no policies.
- Tests run with `supabase test db` (pgTAP), like `supabase/tests/vocab_tick.test.sql`.

## Files

- Create: `supabase/migrations/20261205000001_pipeline.sql`
- Create: `supabase/tests/pipeline.test.sql`
- Create: `supabase/rollback/20261205000001_pipeline.down.sql` <!-- Updated: Red Team 2026-12-02 - scoped down script -->

## Schema additions

```sql
alter table language_packs add column enrich_source text not null default 'freedict'
  check (enrich_source in ('freedict', 'oewn'));
alter table pack_words
  add column source   text not null default 'freedict' check (source in ('freedict', 'oewn')),
  add column context  text,                      -- staging only: book sentence of a word not yet enriched
  add column attempts int  not null default 0,   -- transient enrichment failures
  add constraint pack_words_context_staging check (enrich_status <> 'done' or context is null);
alter table pack_word_translations add column attempts int not null default 0;

create table pipeline_jobs (
  id           uuid primary key default gen_random_uuid(),
  pack_id      uuid not null references language_packs (id) on delete cascade,
  step         text not null check (step in ('enrich', 'translate')),
  lang         text check (lang ~ '^[a-z]{2,3}$'),          -- set iff step = 'translate'
  status       text not null default 'queued'
               check (status in ('queued', 'running', 'waiting_quota', 'done', 'failed')),
  total int not null default 0, done int not null default 0, failed int not null default 0,
  lease_until  timestamptz,                                  -- one batch at a time
  last_error   text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check ((step = 'translate') = (lang is not null))
);
create unique index pipeline_jobs_active on pipeline_jobs (pack_id, step, coalesce(lang, ''))
  where status in ('queued', 'running', 'waiting_quota');

create table translation_quota (
  provider        text primary key check (provider in ('azure', 'google', 'deepl')),
  enabled         boolean not null default false,            -- the on/off switch, no deploy
  rank            int not null,                              -- rotation order from phase 1
  gloss_method    text not null,                             -- 'lookup_alignment' | 'word_pos' | 'context'
  free_chars      bigint not null,                           -- free quota per period
  stop_ratio      numeric not null default 0.95 check (stop_ratio > 0 and stop_ratio <= 0.95),
  period_day      int not null default 1 check (period_day between 1 and 28),
  period_start    date not null,
  chars_used      bigint not null default 0 check (chars_used >= 0),
  exhausted_until timestamptz,
  last_error      text,
  updated_at      timestamptz not null default now()
);
```

<!-- Updated: Red Team 2026-12-02 - context single source --> `pack_words.context` is a staging field only: it holds a book sentence while the word has no entry, is merged into `entry.context` when the word becomes `done`, and is then cleared (the check above), so a sentence lives in exactly one place.

Seed: `azure` rank 1, 2,000,000; `google` rank 2, 500,000; `deepl` rank 3, 500,000; all `enabled = false`; `gloss_method` and `rank` as decided in phase 1. Backfill: existing `pack_words.source = 'freedict'` (the default does it); English pack `enrich_source = 'freedict'`.

<!-- Updated: Red Team 2026-12-02 - translation rows on enrich done --> Trigger `pack_words_translation_rows` (after insert or update of `enrich_status`): when a word becomes `done`, insert a `pending` `pack_word_translations` row for each language in the pack's `target_langs` that has none, so words enriched while a translate job is active are picked up by that job.

## Functions (all `service_role` only)

| Function | Behaviour |
|---|---|
| `pipeline_pack_create(slug, name, source_lang, target_langs, enrich_source)` | Draft pack; same slug with same values returns it, different values raise `23505`. |
| `pipeline_pack_update(slug, patch jsonb)` | `status`, `enrich_source`, `target_langs`; unknown keys raise. |
| `pipeline_add_words(slug, origin, words jsonb)` | `[{word, context?}]`, max 1,000; normalises `lower(btrim())`; new words `pending` with the pack's source and the sentence in `context`. Existing not-done word: fills an empty `context`. <!-- Updated: Red Team 2026-12-02 - context on done words --> Existing `done` word whose `entry.context` is empty: patches `entry.context` (translations untouched; context is not translated). Returns `{added, existing, context_set, invalid: [{index, reason}]}`. |
| `pipeline_put_entries(slug, source, entries jsonb)` | `[{word, entry}` or `{word, error}]` from the CLI (WordNet); writes only words not `done`; <!-- Updated: Red Team 2026-12-02 - strip translations --> stores `entry - 'translations'` with the staged `context` merged in and cleared, `source` set; entry → `done`, error → `failed`. Returns `{stored, failed, kept_done}`. Entries are validated by the Worker with `envelope::check_vocab` before the call. Adds the source's licence to `sources` once. |
| `pipeline_words(slug, status, after, limit)` | Words of the pack with that `enrich_status`, ordered by `word`, keyset-paged after `after`, max 1,000 (the CLI's WordNet input). |
| `pipeline_job_start(slug, step, lang)` | Returns the active job if one exists; else resets that step's `failed` rows to `pending` (attempts 0), inserts missing `pack_word_translations` rows as `pending` for enriched words (translate), and creates the job with `total`. `lang` must be in `target_langs`; `enrich` on an `oewn` pack raises (the CLI enriches it). |
| `pipeline_claim(steps, limit, lease_seconds, min_chars)` | <!-- Updated: Red Team 2026-12-02 - skip locked claim --> `update pipeline_jobs set status = 'running', lease_until = … where id = (select id … where lease free and (status in ('queued','running') or (status = 'waiting_quota' and some enabled provider has headroom ≥ min_chars)) order by created_at for update skip locked limit 1) returning …`; then returns up to `limit` pending items with their **version** (`pack_words.updated_at`), entry or context, and existing `reviewed_fields` and values. Null when nothing is runnable. `min_chars` is one word's estimate (phase 1 measurement). |
| `pipeline_enrich_apply(job, results jsonb)` | Per word `done` (`entry - 'translations'`, staged `context` merged in and cleared), `failed` (permanent reason) or `retry` (attempts + 1; `failed` with the last error at 3). Adds the source's licence to `sources` once. Recounts, releases the lease, sets `done` when nothing is pending. |
| `pipeline_translate_apply(job, provider, results jsonb)` | Per word `{version, gloss, meanings}` or `retry`/`failed`. <!-- Updated: Red Team 2026-12-02 - version check --> A word whose current `pack_words.updated_at` differs from `version`, or whose translation row is no longer `pending`, is not written and counts as `retry` (its row was reset by the entry change). Shape must match `entry.meanings` (lengths, example counts) or the word fails with the reason. Values at paths in `reviewed_fields` are kept from the stored row. Sets `provider`, adds the provider's attribution to `sources` once, recounts, releases. |
| `pipeline_job_wait(job, error)` | `waiting_quota`, releases the lease, keeps `last_error`. |
| `quota_reserve(provider, chars) → date` | Rolls the period when `now()` passed the next `period_day` (UTC; resets `chars_used`, clears `exhausted_until`); <!-- Updated: Red Team 2026-12-02 - period-tagged reservation --> returns the `period_start` the reservation belongs to and adds `chars` only when enabled, not exhausted and `chars_used + chars <= free_chars * stop_ratio`; null otherwise. Row lock, so two batches cannot both pass. |
| `quota_adjust(provider, period_start, delta)` | Reconciles with the billed count or refunds (negative delta). Ignored when `period_start` is not the current period; never takes `chars_used` below 0. |
| `quota_exhaust(provider, until, error)` | Marks exhausted until `until` (null = next period start). |
| `pipeline_status(slug)` | Pack row, `sources`, <!-- Updated: Red Team 2026-12-02 - reuse pack_counts --> counts from the schema plan's `pack_counts(pack_id)` (no own aggregation), the last 10 failed words with reasons, active and recent jobs. |
| `pipeline_providers()` | Quota rows with `remaining = floor(free_chars * stop_ratio) - chars_used`. |
| `pipeline_provider_set(provider, enabled)` | The switch. |

## Tasks & Steps

1. [ ] Write the migration: columns, constraint, trigger, tables, index, seed, grants (revoke all from `anon, authenticated`; RLS on; no policies), functions above.
2. [ ] Licence texts as constants in one SQL function `pipeline_source_entry(key)`: `freedict` (Free Dictionary API, Wiktionary, CC BY-SA), `oewn` (Open English WordNet 2025, CC BY 4.0, attribution to Princeton WordNet and the OEWN team), `azure`, `google` ("Translated by Google", attribution required), `deepl`.
3. [ ] pgTAP `pipeline.test.sql`: add-words twice → no duplicates; context staged then merged and cleared at `done`; add-words on a `done` word with empty `entry.context` patches it and leaves translations untouched; `put_entries` with a `translations` key stores the entry without it; job start idempotent; failed reset; a word reaching `done` during an active translate job gets its pending row; claim returns nothing while leased and again after expiry; `translate_apply` with a stale version writes nothing and counts `retry`; enrich retry → failed after 3; translate apply keeps reviewed paths; shape mismatch fails the word; reserve stops at 95% (both sides of the boundary); `quota_adjust` for an earlier period is ignored and never drives `chars_used` below 0; period roll resets; disabled provider refuses; `waiting_quota` job is claimable only when headroom ≥ `min_chars`; sources entry added once; `pipeline_status` counts equal `pack_counts`; `anon`/`authenticated` cannot read the new tables or execute any function.
4. [ ] <!-- Updated: Red Team 2026-12-02 - concurrent claim test --> Concurrent claim: a pgTAP case using `dblink` to a second local session (two claims on one job → exactly one gets it). If `dblink` is unavailable on the local stack, a documented manual check with two `psql` sessions in `reports/phase-02.md`.
5. [ ] <!-- Updated: Red Team 2026-12-02 - scoped down script --> Write the down script: drops the trigger, functions, `pipeline_jobs`, `translation_quota`, the added columns and constraint, and nothing else. Rehearse locally: `supabase db reset`, apply down, `supabase test db` shows the schema plan's tests still pass; re-apply the migration.
6. [ ] `supabase db reset && supabase test db` twice; the schema plan's tests still pass.

## Verification

- `supabase db reset && supabase test db` passes (schema plan tests plus `pipeline.test.sql`).
- Down-script rehearsal recorded in `reports/phase-02.md`.

## Risk Assessment

| Risk | L x I | Signal | Response |
|---|---|---|---|
| New column defaults or the staging check break the schema plan's `vocab_upsert` | L x M | its pgTAP fails | `vocab_upsert` writes `done` rows with no `context` column value; if a test still fails, stop and raise a cross-plan note, do not edit its functions |
| Two batches overspend a quota | L x H | `chars_used` above the threshold in tests | row lock in `quota_reserve`; `skip locked` claim; concurrent test in step 4 |
| A stale translation overwrites a changed entry | M x H | version test fails | version check in `pipeline_translate_apply` |
| Period roll at the wrong day | M x M | counter resets early | `period_day` per provider from phase 1; Google also capped daily by the console |

## Rollback

Locally: `supabase db reset` at the previous migration. Live: run `supabase/rollback/20261205000001_pipeline.down.sql` (only this plan's objects; the web-app plan's tables are untouched) and delete the version from `supabase_migrations.schema_migrations`. A full dump restore is the last resort; see phase 3 rollback for the quota snapshot rule.
