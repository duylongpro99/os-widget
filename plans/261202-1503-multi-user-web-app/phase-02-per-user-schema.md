---
phase: 2
title: "Per-user schema and SQL tests"
status: pending
priority: P1
effort: "11h"
dependencies: [1]
---

# Phase 2: Per-user schema and SQL tests

## Goal

One additive migration that adds users, devices, link codes, per-user packs and word state, scopes `items`
and `events` by user, moves Realtime to a per-user broadcast, rewrites `vocab_tick` per user, and drops
`pack_words.sent_at`; existing data becomes the owner's. A drafted post-deploy migration contracts the old
constraints later. Both have rehearsed down scripts. Covered by pgTAP.

## Context

- `items`, `events`, trigger `record_item_event`: `supabase/migrations/20261122000000_items_events.sql:4-56`.
- Anon grant, policy and publication: `supabase/migrations/20261123000000_access_realtime_cleanup.sql:16-42`;
  `purge_old_rows` `:57-70`.
- Global settings keys and old `vocab_tick` (status set, advisory lock, item insert):
  `supabase/migrations/20261124000000_vocab.sql:35-42`, `:96-276`.
- The live Worker upserts with `items?on_conflict=dedupe_key` (`crates/worker/src/items.rs:95`); without a
  single-column unique on `dedupe_key` PostgREST answers 42P10 and the Worker returns 502.
- Pack contract: `plans/261202-1450-language-pack-schema/plan.md` (sender reads published packs, `enrich_status
  = 'done'`, body from `pack_word_body`, stored entries never carry `translations`). Its migration is
  `20261203000000_language_packs.sql`; it also owns `pack_counts()`.
- Pattern: revoke all from `anon, authenticated`, RLS on with no policies, functions `security invoker`,
  `search_path = ''`, execute for `service_role` only.

## Files

- Create: `supabase/migrations/20261204000000_multi_user.sql` (expand only)
- Create: `supabase/rollback/20261204000000_multi_user.down.sql` (outside `migrations/`, never pushed)
- Draft, **not committed in this phase**: `20261204000100_contract_items.sql` and its down script, text kept in
  `reports/contract-items-draft.sql`; phase 7 step 7 commits them after the Worker deploy
  <!-- Updated: Red Team 2026-12-02 - post-deploy migration out of the branch until deploy -->
- Create: `supabase/tests/multi_user.test.sql` (users, devices, link codes, scoping, grants, broadcast)
- Create: `supabase/tests/vocab_tick_per_user.test.sql`
- Modify: `supabase/tests/vocab_tick.test.sql` (remove or port assertions on global settings / `sent_at`;
  every removed assertion is listed in the phase report with its replacement)

## Schema

```sql
create table users (
  id               uuid primary key default gen_random_uuid(),
  clerk_user_id    text unique,                -- null only for the owner row until the operator binds it
  email            text,
  is_owner         boolean not null default false,
  translation_lang text not null default 'system' check (translation_lang = 'system' or translation_lang ~ '^[a-z]{2,3}$'),
  timezone         text not null default 'UTC', -- IANA; validated in user_update_settings
  interval_minutes integer not null default 60 check (interval_minutes between 5 and 1440),
  vocab_enabled    boolean not null default true,
  signal_topic     text not null unique default encode(extensions.gen_random_bytes(16), 'hex'),
  last_sent_at     timestamptz,
  next_check_at    timestamptz,                -- earliest time vocab_tick looks at this user again
  created_at       timestamptz not null default now()
);
create unique index users_one_owner on users (is_owner) where is_owner;
create index users_next_check on users (next_check_at nulls first) where vocab_enabled;

create table devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users on delete cascade,
  name text not null, token_hash text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  created_at timestamptz not null default now(), last_used_at timestamptz);

create table link_codes (
  code_hash text primary key, user_id uuid not null references users on delete cascade,
  challenge text not null, expires_at timestamptz not null, used_at timestamptz);

create table user_packs (
  user_id uuid references users on delete cascade, pack_id uuid references language_packs on delete cascade,
  enabled boolean not null, primary key (user_id, pack_id));

create table user_word_state (
  user_id uuid not null references users on delete cascade, pack_id uuid not null, word text not null,
  last_sent_at timestamptz, known_at timestamptz,
  primary key (user_id, pack_id, word),
  foreign key (pack_id, word) references pack_words (pack_id, word) on delete cascade);
```

<!-- Updated: Red Team 2026-12-02 - expand/contract for items uniqueness and default -->
`items` gains `user_id uuid not null references users on delete cascade` (backfilled to the owner, temporary
default = owner id so the old Worker keeps publishing), `vocab_pack_id uuid` and `vocab_word text` (set by the
sender; used by "Đã thuộc" from the app). The migration **adds** `unique (user_id, dedupe_key)` and **keeps**
`unique (dedupe_key)`, so the old Worker's `on_conflict=dedupe_key` and the new Worker's
`on_conflict=user_id,dedupe_key` both work. `events` gains `user_id uuid not null` (backfilled via `items`,
else owner) and an index `(user_id, seq)`.

Post-deploy draft `20261204000100_contract_items.sql`: `alter table items alter column user_id drop default;
alter table items drop constraint items_dedupe_key_key;`. Its down script restores both.

## Functions (all `service_role` only)

| Function | Behaviour |
|---|---|
| `web_user(p_clerk_id, p_email) → users` | Existing clerk id: refresh email, return row. Else insert a plain user and enable every published pack. Never binds the owner. <!-- Updated: Red Team 2026-12-02 - no auto owner binding --> |
| `owner_bind(p_clerk_id) → void` | Operator-only (run via psql). Binds the unbound owner row to the observed `sub`; if `web_user` already created a plain row for that id, deletes it first only when it has no devices and no items, else raises. Raises when the owner is already bound to a different id. |
| `device_user(p_token_hash) → uuid` | User of the device or null; sets `last_used_at` when older than 1 day. |
| `link_start(p_user, p_code_hash, p_challenge)` | Inserts a code valid 5 minutes. |
| `link_redeem(p_code_hash, p_verifier_hash, p_name, p_token_hash) → jsonb` | Atomically marks the code used if unused, unexpired and `p_verifier_hash` (base64url SHA-256 of the verifier) equals `challenge`; inserts the device; returns `{user_id, device_id}` or null. |
| `user_rotate_topic(p_user) → text` | Sends `settings` on the **current** topic, then sets a fresh `signal_topic`. Called after every device delete or unlink, so remaining devices refetch `GET /me` and the revoked one keeps only a dead topic. <!-- Updated: Red Team 2026-12-02 - rotate topic on revoke --> |
| `user_update_settings(p_user, jsonb)` | Validates keys; `timezone` must exist in `pg_timezone_names`; raises `22023` on bad input; clears `next_check_at`; then `realtime.send('{}', 'settings', 'u:' || signal_topic, false)`. |
| `user_set_pack(p_user, p_pack, p_enabled)` | Only published packs; raises otherwise; clears `next_check_at`. |
| `user_mark_known(p_user, p_pack, p_word, p_known boolean)` | Upsert `known_at = now()` or null; unmark clears `next_check_at`. |
| `item_mark_known(p_user, p_item_id) → boolean` | Reads `vocab_pack_id`, `vocab_word` of the user's item; false when not a vocab item of that user. |
| `vocab_tick_user(p_user, p_now default now()) → jsonb` | Below. |
| `vocab_tick() → jsonb` | Advisory lock; due users = `vocab_enabled`, (`next_check_at` null or `<= now`) and (`last_sent_at` null or `<= now - interval + 1 min`), ordered by `next_check_at nulls first, last_sent_at nulls first`, at most 50; returns `{status, sent, exhausted_today, not_due, warnings}`. `status` is `sent` if any user got a card, `exhausted_today` if every due user was exhausted, else `idle`. |

`vocab_tick_user`: day start = `date_trunc('day', p_now at time zone tz) at time zone tz`. Candidates =
`pack_words` in packs the user enabled, `status = 'published'`, `enrich_status = 'done'`, minus rows of
`user_word_state` with `known_at` set or `last_sent_at >= day start`. Order by `last_sent_at nulls first`,
then `random()`. None → `{status: 'exhausted_today'}` and `next_check_at` = next local midnight (also when the
user has no enabled pack), nothing else written. Else insert the item (`kind vocab`, `source vocab-cron`,
priority and ttl from the remaining global `settings` keys, title/summary as today,
`body = pack_word_body(pack_id, word)`, `dedupe_key 'vocab:<pack slug>:<word>:<UTC minute>'`, `user_id`,
`vocab_pack_id`, `vocab_word`), upsert `user_word_state.last_sent_at = p_now`, set `users.last_sent_at`.
<!-- Updated: Red Team 2026-12-02 - next_check_at prevents starvation by exhausted users -->

## Tasks & Steps

1. [ ] Tables, indexes, grants, RLS as above; owner row (unbound) inserted with `interval_minutes`,
   `vocab_enabled` and `last_sent_at` copied from `settings` (`vocab_interval_minutes` clamped to 5..1440);
   owner gets `user_packs` for every published pack.
2. [ ] Backfill `items.user_id`, `events.user_id`; add the composite unique next to the existing one; set the
   temporary default with `execute format(...)` using the owner id.
   <!-- Updated: Red Team 2026-12-02 - backfill vocab item keys -->
   Backfill `items.vocab_word = lower(btrim(body->>'word'))` and `vocab_pack_id` = the English pack id where
   `kind = 'vocab' and source = 'vocab-cron'`, so "Đã thuộc" works on cards sent before the migration.
3. [ ] Seed `user_word_state` for the owner from `pack_words.sent_at` (so today's history counts), then
   `drop index` on `sent_at` and `alter table pack_words drop column sent_at`.
4. [ ] `record_item_event` writes `user_id`; new trigger `events_signal` (`after insert`, `security definer`,
   `search_path = ''`) calls `realtime.send('{}'::jsonb, 'signal', 'u:' || topic, false)`.
5. [ ] `revoke select on events from anon`, `drop policy "anon can read events"`, drop `events` from
   `supabase_realtime` (guarded like the add).
6. [ ] Functions above; replace `vocab_tick`; delete obsolete settings keys (`vocab_enabled`,
   `vocab_interval_minutes`, `vocab_when_exhausted`, `vocab_last_sent_at`); `create or replace
   purge_old_rows` adding `delete from link_codes where expires_at < now() - interval '1 day'`.
7. [ ] <!-- Updated: Red Team 2026-12-02 - down scripts touch only this plan's objects -->
   Down script for the main migration, touching only this plan's objects: restore `pack_words.sent_at` from
   the owner's `user_word_state` and its index, the old `vocab_tick` and settings keys (values from the owner
   row), the old `record_item_event` and `purge_old_rows`, the anon grant, policy and publication entry; drop
   `events_signal`, the new columns, functions and tables. It never touches the pack tables' other columns,
   `pack_word_translations` or any pipeline object (`translation_quota`, jobs).
8. [ ] `multi_user.test.sql`: `web_user` never binds the owner; `owner_bind` binds once, removes an empty
   plain row with the same id, raises when that row owns devices or items, raises on rebinding to another id;
   new user gets published packs only; `device_user` null for unknown and revoked; `link_redeem` rejects wrong
   verifier, expired, reused code; dedupe per user (same key, two users, two rows); both uniques present
   before the contract migration; events carry `user_id`; backfilled vocab items have `vocab_word` and
   `vocab_pack_id`; anon cannot select `events`, `users`, `devices`; `events` not in publication; broadcast
   writes one `realtime.messages` row with topic `u:<topic>` per event; `user_rotate_topic` sends `settings`
   on the old topic and changes the topic; `user_update_settings` rejects bad timezone and lang.
9. [ ] `vocab_tick_per_user.test.sql`: two users with different timezones and 3-word pack; 288 calls of
   `vocab_tick_user` 5 minutes apart over one local day → no word twice per user per local day, then
   `exhausted_today` with `next_check_at` at the next local midnight; next local day sends again preferring
   never-sent then oldest; known word never sent; unmark returns it; disabled pack and draft pack skipped;
   pending words skipped; body equals `pack_word_body`; `vocab_tick` respects interval and `vocab_enabled`.
   <!-- Updated: Red Team 2026-12-02 - starvation test -->
   Starvation case: 60 exhausted users plus 1 sendable user → after one `vocab_tick` the exhausted users have
   `next_check_at` set, and the sendable user gets a card no later than the second call.
10. [ ] `supabase db reset && supabase test db` twice on a fresh stack; then with the contract draft copied
    into `migrations/` temporarily (tests still pass), then removed again.

## Verification

- `supabase db reset && supabase test db`
- Rehearsal: local stack at the schema plan's migration with a copy of live-shaped rows (a few items, events,
  pack words with `sent_at`), then apply this migration: counts equal, every row owned by the owner.
- <!-- Updated: Red Team 2026-12-02 - old Worker against migrated stack -->
  Old Worker rehearsal: `wrangler dev` of the current `main` Worker build against the migrated local stack;
  `POST /items` with and without `dedupe_key` (and a repeat of the same key) returns 201/200, never 502.
- Down rehearsal: apply the migration, run the down script, `supabase test db` of the schema plan's tests and
  the old `vocab_tick.test.sql` pass; then apply the migration again cleanly.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| `realtime.send` or `realtime.messages` missing in the local stack | test errors on the trigger | Update the Supabase CLI; if still missing, test the trigger body via a wrapper and verify live in phase 7. |
| A trigger failure blocks every item insert | insert errors after deploy | `realtime.send` is wrapped in `begin … exception when others then raise warning` so a signal never blocks data. |
| More than 50 users due in one tick | `vocab_tick` returns users still due | `next_check_at` keeps exhausted users out; fine at dev-instance scale (100 users max); record per-tick time in phase 8. |
| Ported `vocab_tick.test.sql` loses meaning | an assertion removed | Every removal maps to a per-user test, listed in the report. |
| Down script drifts from the migration | down rehearsal fails | Down rehearsal is part of verification; rerun after every migration edit. |

## Rollback

Run `supabase/rollback/20261204000000_multi_user.down.sql` (after the contract down script, if that one was
applied), then redeploy the previous Worker. Full dump restore is last resort only (phase 7).
<!-- Updated: Red Team 2026-12-02 - rollback via down scripts -->
