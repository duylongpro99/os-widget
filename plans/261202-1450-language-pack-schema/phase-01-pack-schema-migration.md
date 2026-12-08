---
phase: 1
title: "Pack schema migration and SQL tests"
status: completed
priority: P1
effort: "6h"
dependencies: []
---

# Phase 1: Pack schema migration and SQL tests

## Goal

One migration that creates the pack tables, moves `vocab_words` into a published "English" pack, and makes
`vocab_upsert` and `vocab_tick` work on the new tables with unchanged behaviour, covered by pgTAP.

## Context

- Current schema: `supabase/migrations/20261124000000_vocab.sql` (`vocab_words` lines 9-19, `vocab_upsert`
  52-83, `vocab_tick` 96-276, grants 278-283).
- Current tests: `supabase/tests/vocab_tick.test.sql` (pgTAP, `plan(69)`, run with `supabase test db`).
- Pattern to keep: every table revokes all from `anon` and `authenticated` and enables RLS with no policies;
  functions are `security invoker`, `set search_path = ''`, and executable by `service_role` only.

## Files

- Create: `supabase/migrations/20261203000000_language_packs.sql`
- Modify: `supabase/tests/vocab_tick.test.sql` (point at `pack_words`, keep every existing behaviour check)
- Create: `supabase/tests/language_packs.test.sql`
- Create: `supabase/rollback/20261203000000_language_packs.down.sql` (not applied by `db push`)

## Schema

```sql
create table language_packs (
  id            uuid primary key default gen_random_uuid(),
  slug          text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{0,62}$'),
  name          text not null check (btrim(name) <> ''),
  source_lang   text not null check (source_lang ~ '^[a-z]{2,3}$'),
  target_langs  text[] not null default '{}',   -- each element matches ^[a-z]{2,3}$ (checked by a trigger or check on array_to_string)
  status        text not null default 'draft' check (status in ('draft', 'published')),
  sources       jsonb not null default '[]',     -- [{"name", "url", "license"}], shown on the pack page
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table pack_words (
  pack_id        uuid not null references language_packs (id) on delete cascade,
  word           text not null check (word = lower(btrim(word)) and word <> ''),
  entry          jsonb,                          -- vocab body without translations; null until enriched
  origin         text not null,
  enrich_status  text not null default 'pending' check (enrich_status in ('pending', 'done', 'failed')),
  enrich_error   text,
  added_at       timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  sent_at        timestamptz,                    -- global sender only; the web-app plan drops it
  primary key (pack_id, word),
  check (enrich_status <> 'done' or entry is not null)
);

create table pack_word_translations (
  pack_id          uuid not null,
  word             text not null,
  lang             text not null check (lang ~ '^[a-z]{2,3}$'),
  status           text not null default 'pending' check (status in ('pending', 'done', 'failed')),
  gloss            text,                         -- short meaning in context
  meanings         jsonb,                        -- [{"definition", "examples": [..]}], same shape and length as entry.meanings
  provider         text,                         -- which translation service produced it
  error            text,
  reviewed_fields  text[] not null default '{}', -- field paths an admin edited; never overwritten by a re-run
  updated_at       timestamptz not null default now(),
  primary key (pack_id, word, lang),
  foreign key (pack_id, word) references pack_words (pack_id, word) on delete cascade,
  check (status <> 'done' or (gloss is not null and meanings is not null))
);
```

`pack_counts(p_pack_id uuid) returns jsonb`: word counts per `enrich_status` and translation counts per
`(lang, status)`. The single source of these numbers for the web-app admin page and the pipeline's status call
<!-- Updated: Red Team 2026-12-02 - shared counts -->. `stable`, `security invoker`, `search_path = ''`,
`service_role` only.

Indexes: `pack_words (pack_id, enrich_status)` for the pipeline and `pack_words (sent_at)` replacing
`vocab_words_sent_at`.

`pack_word_body(p_pack_id uuid, p_word text) returns jsonb`: the stored `entry - 'translations'` (a
caller-supplied map never reaches clients), plus <!-- Updated: Red Team 2026-12-02 - strip smuggled translations -->
`"translations": {"<lang>": {"gloss": ..., "meanings": [...], "provider": ...}}` built from rows with `status = 'done'` whose
`lang` is in the pack's `target_langs`. No `translations` key when there is none, so today's bodies stay
byte-for-byte the same. `stable`, `security invoker`, `search_path = ''`, `service_role` only.

## Tasks & Steps

1. [x] Write the migration: the three tables, indexes, grants (revoke all from `anon, authenticated`, RLS on, no
   policies), `pack_word_body`.
2. [x] Seed the English pack in the same migration: slug `english`, name `English`, `source_lang 'en'`,
   `target_langs '{vi}'`, `status 'published'`, `sources` = `[{"name": "Free Dictionary API (Wiktionary)", "url": "https://dictionaryapi.dev",
   "license": "CC BY-SA 3.0 (API response); Wiktionary text CC BY-SA 4.0"}]`, per
   `plans/reports/researcher-261202-2146-translation-providers.md` lines 86-89.
3. [x] Copy every `vocab_words` row into `pack_words` with `enrich_status 'done'`, keeping `entry`, `origin`,
   `added_at`, `sent_at`. Compare row counts inside the migration and `raise exception` when they differ, so a
   bad copy rolls the whole migration back. Then drop `vocab_words` and its index.
4. [x] Replace `vocab_upsert(p_origin, p_words)` with the same signature and semantics, writing into the English
   pack (`enrich_status 'done'`, keep `added_at`, keep stored `context` when the new entry has none, last
   occurrence in a batch wins). The Worker and CLI do not change. Additional rules
   <!-- Updated: Red Team 2026-12-02 - re-ingest keeps translations valid -->:
   - store `entry - 'translations'`;
   - when the stored `entry` actually changes, set that word's `pack_word_translations` rows to `pending` and
     drop from `reviewed_fields` every path that no longer exists in the new entry, so a re-ingest never leaves a
     `done` translation that no longer matches its source;
   - never name `sent_at` in the function body (the web-app plan drops that column; plpgsql resolves columns at
     run time, so a reference would break `POST /vocab/words` after that migration).
   The pipeline plan later re-targets `os-widget ingest` at the pipeline and retires this function.
5. [x] Replace `vocab_tick()` with the same settings, statuses, advisory lock, rotation, priority, ttl and
   `dedupe_key 'vocab:<word>:<minute>'`; candidates are `pack_words` of published packs with
   `enrich_status 'done'`; the item body is `pack_word_body(pack_id, word)`; rotation clears `sent_at` only
   inside published packs. With more than one published pack a word key is the pair, so the "do not resend
   the word just sent" check compares `(pack_id, word)`.
6. [x] Port `vocab_tick.test.sql` to the new tables; every current assertion keeps its meaning.
7. [x] Add `language_packs.test.sql` (also covers: `pack_word_body` ignores a `translations` key stored inside
   `entry`; `vocab_upsert` with a changed entry resets `done` translations to `pending` and prunes stale reviewed
   paths, and with an unchanged entry leaves them alone; `pack_counts` numbers; every new function revokes
   execute from `public, anon, authenticated`): constraint checks (bad slug, bad lang, `done` without entry, `done`
   translation without gloss), cascade delete, `pack_word_body` with no translation (key absent), with a done
   `vi` row (present), with a pending row and with a language outside `target_langs` (both absent);
   `vocab_tick` skips draft packs and pending words; grants: `anon` and `authenticated` cannot read the three
   tables or execute `pack_word_body`.
8. [x] Run the migration twice on a fresh local stack (`supabase db reset`) to confirm it applies cleanly; if
   the missing `supabase/seed.sql` referenced by `supabase/config.toml` breaks `db reset`, fix that config line
   in this phase and say so in the report.

## Verification

- `supabase db reset && supabase test db` passes locally.
- A local dataset of the live shape (export a few `vocab_words` rows before the migration, insert them into a
  fresh stack at the previous migration, then apply this one) ends with equal counts and identical `entry`
  values.

## Risk Assessment

- Copy loses rows or `context`: the in-migration count check aborts, and the step 3 local rehearsal compares
  entries. Rollback on live is restoring the pre-migration dump (phase 3).
- Rollback without a full restore: write `supabase/rollback/20261203000000_language_packs.down.sql` (recreate
  `vocab_words` from `pack_words` of the English pack, restore the old functions, drop the pack tables) and
  rehearse it locally after step 8. <!-- Updated: Red Team 2026-12-02 - per-migration down script -->
- `vocab_tick` semantic drift: the ported test file is the guard; any assertion that had to change its meaning
  is a stop-and-ask, not a silent edit.
