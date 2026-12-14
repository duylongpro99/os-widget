---
phase: 2
title: "Per-user schema"
status: completed
priority: P1
effort: "10h"
dependencies: []
---

# Phase 2: Per-user schema

## Goal

One additive migration adds accounts, devices, sign-in codes, web sessions, pack ownership and per-user word
state; scopes `items` and `events` by user; moves Realtime to a per-user broadcast; rewrites `vocab_tick` per
user; adds price and description to packs; and drops `pack_words.sent_at`. Existing data becomes the owner's.
A drafted post-deploy migration contracts the old constraints later. Both have down scripts.

## Context

- `items`, `events`, trigger `record_item_event`: `supabase/migrations/20261122000000_items_events.sql`.
- Anon grant, policy, publication, `purge_old_rows`: `supabase/migrations/20261123000000_access_realtime_cleanup.sql`.
- Global settings and the first `vocab_tick`: `supabase/migrations/20261124000000_vocab.sql`.
- Packs: `supabase/migrations/20261203000000_language_packs.sql` (`language_packs` has no price or
  description); the current `vocab_tick` (uses `pack_words.sent_at`), `pack_update` (keys `name`,
  `target_langs`, `status`, `sources`) and `pack_counts()`: `supabase/migrations/20261213000000_pack_import.sql`.
- The live Worker upserts with `items?on_conflict=dedupe_key` (`crates/worker/src/items.rs`); without a
  single-column unique PostgREST answers 42P10, so the unique stays until the contract migration.
- Pattern: revoke all from `anon, authenticated`, RLS on with no policies, functions `security invoker`,
  `search_path = ''`, execute for `service_role` only.

## Files

- Create: `supabase/migrations/20261214000000_multi_user.sql` (expand only)
- Create: `supabase/rollback/20261214000000_multi_user.down.sql` (never pushed)
- Draft, not committed here: `20261214000100_contract_items.sql` and its down script, kept in
  `reports/contract-items-draft.sql`; phase 7 commits them after the Worker deploy
- Create: `plans/261202-1503-multi-user-web-app/reports/phase-02.md` (existing tests the change breaks)

## Schema

```sql
create table users (
  id               uuid primary key default gen_random_uuid(),
  email            text unique check (email = lower(email)),  -- null only for the owner until bound
  is_owner         boolean not null default false,
  timezone         text not null default 'UTC',               -- IANA; validated in user_update_settings
  interval_minutes integer not null default 60 check (interval_minutes between 5 and 1440),
  vocab_enabled    boolean not null default true,
  signal_topic     text not null unique default encode(extensions.gen_random_bytes(16), 'hex'),
  last_sent_at     timestamptz,
  next_check_at    timestamptz,
  created_at       timestamptz not null default now()
);
create unique index users_one_owner on users (is_owner) where is_owner;
create index users_next_check on users (next_check_at nulls first) where vocab_enabled;

create table devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users on delete cascade,
  name text not null, token_hash text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  created_at timestamptz not null default now(), last_used_at timestamptz);

create table login_codes (               -- at most one live code per user
  user_id uuid primary key references users on delete cascade,
  code_hash text not null, expires_at timestamptz not null, failed integer not null default 0);

create table web_sessions (
  token_hash text primary key check (token_hash ~ '^[0-9a-f]{64}$'),
  user_id uuid not null references users on delete cascade,
  expires_at timestamptz not null, created_at timestamptz not null default now());

create table user_packs (
  user_id uuid references users on delete cascade, pack_id uuid references language_packs on delete cascade,
  enabled boolean not null default true, acquired_at timestamptz not null default now(),
  primary key (user_id, pack_id));

create table user_word_state (
  user_id uuid not null references users on delete cascade, pack_id uuid not null, word text not null,
  last_sent_at timestamptz, known_at timestamptz,
  primary key (user_id, pack_id, word),
  foreign key (pack_id, word) references pack_words (pack_id, word) on delete cascade);

alter table language_packs
  add column description text not null default '',
  add column price_vnd integer not null default 0 check (price_vnd >= 0);
```

`items` gains `user_id uuid not null references users on delete cascade` (backfilled to the owner, temporary
default = owner id so the old Worker keeps publishing), `vocab_pack_id uuid` and `vocab_word text`. The
migration adds `unique (user_id, dedupe_key)` and keeps `unique (dedupe_key)`. `events` gains `user_id uuid not
null` (backfilled through `items`, else owner) and an index `(user_id, seq)`.

Contract draft: `alter table items alter column user_id drop default; alter table items drop constraint
items_dedupe_key_key;`. Its down script restores both.

## Functions (all `service_role` only)

Codes and tokens arrive already hashed (SHA-256 hex, computed in the Worker); the database never sees them in
clear. Code hashes are `sha256(user_id || ':' || code)`.

| Function | Behaviour |
|---|---|
| `account_register(p_email, p_name, p_token_hash, p_code_hash default null) → jsonb` | Unknown email: create the user and the device, return `{user_id, created: true}`. Known email: needs `p_code_hash` matching that user's live code (same rules as `login_code_check`), then adds the device; else returns `{error: 'email_taken'}` or `{error: 'invalid_code'}`. Never creates a second owner. |
| `owner_bind(p_email) → void` | Operator-only. Sets the email of the unbound owner row; raises when another row already has that email or the owner is bound to another email. |
| `device_user(p_token_hash) → uuid` | User of the device or null; sets `last_used_at` when older than 1 day. |
| `device_delete(p_token_hash) → void` | Deletes the calling device. |
| `login_code_issue(p_user, p_code_hash, p_expires_at) → void` | Upserts the user's single live code with `failed = 0`. |
| `login_code_check(p_email, p_code_hash) → uuid` | Returns the user and deletes the code when it matches and is unexpired; on a mismatch increments `failed` and deletes the code at 5; returns null otherwise. |
| `web_session_start(p_user, p_token_hash, p_expires_at)` / `web_session_user(p_token_hash) → uuid` / `web_session_end(p_token_hash)` | Session rows; `web_session_user` ignores expired rows. |
| `user_update_settings(p_user, jsonb)` | Keys `vocab_enabled`, `interval_minutes`, `timezone` (must exist in `pg_timezone_names`); raises `22023` on bad input; clears `next_check_at`. |
| `store_list(p_user) → jsonb` | Published packs with `description`, `price_vnd`, `pack_counts()`, `owned`, `enabled`. |
| `store_pack(p_user, p_slug) → jsonb` | One published pack as above plus `sources` and up to six sample bodies from `pack_word_body`, ordered by word. Null for unknown or draft. |
| `user_acquire_pack(p_user, p_pack) → text` | `ok` (inserted or already owned), `not_found` (not published), `not_for_sale` (`price_vnd > 0`). Clears `next_check_at`. |
| `user_set_pack(p_user, p_pack, p_enabled)` | Only owned packs; raises `22023` otherwise; clears `next_check_at`. |
| `user_words(p_user, p_filter) → jsonb` | `recent`: sent in the last 7 days, not known; `known`: known list. |
| `user_mark_known(p_user, p_pack, p_word, p_known boolean)` | Upsert `known_at = now()` or null; unmark clears `next_check_at`. |
| `item_mark_known(p_user, p_item_id) → boolean` | Uses the item's `vocab_pack_id`, `vocab_word`; false when not a vocab item of that user. |
| `admin_users() → jsonb` | Email, created, devices, owned packs, last card. |
| `pack_update` (replaced) | Also accepts `description` and `price_vnd`; everything else unchanged. |
| `vocab_tick_user(p_user, p_now default now()) → jsonb` / `vocab_tick() → jsonb` | Below. |

`vocab_tick_user`: day start = `date_trunc('day', p_now at time zone tz) at time zone tz`. Candidates =
`pack_words` of packs the user owns and enabled, `status = 'published'`, `enrich_status = 'done'`, minus rows of
`user_word_state` with `known_at` set or `last_sent_at >= day start`. Order by `last_sent_at nulls first`, then
`random()`. None → `{status: 'exhausted_today'}` and `next_check_at` = next local midnight (also when nothing is
enabled). Else insert the item exactly as the current `vocab_tick` builds it (title, summary, kind label,
priority and ttl from `settings`), with `body = pack_word_body(pack_id, word)`, `dedupe_key
'vocab:<pack slug>:<word>:<UTC minute>'`, `user_id`, `vocab_pack_id`, `vocab_word`; upsert
`user_word_state.last_sent_at`; set `users.last_sent_at`.

`vocab_tick`: advisory lock; due users = `vocab_enabled`, (`next_check_at` null or `<= now`) and
(`last_sent_at` null or `<= now - interval + 1 min`), ordered by `next_check_at nulls first, last_sent_at nulls
first`, at most 50; returns `{status, sent, exhausted_today, not_due, warnings}`.

## Tasks & Steps

1. [x] Tables, columns, indexes, grants, RLS. Owner row (email null) with `interval_minutes`, `vocab_enabled`,
   `last_sent_at` copied from `settings` (interval clamped to 5..1440); owner owns and enables every published
   pack.
2. [x] Backfill `items.user_id`, `events.user_id`; composite unique next to the old one; temporary default via
   `execute format(...)` with the owner id. Backfill `vocab_word = lower(btrim(body->>'word'))` and
   `vocab_pack_id` for `kind = 'vocab' and source = 'vocab-cron'` items, matched to the pack that holds the word.
3. [x] Seed the owner's `user_word_state` from `pack_words.sent_at`, then drop its index and the column.
4. [x] `record_item_event` writes `user_id`; trigger `events_signal` (`after insert`, `security definer`,
   `search_path = ''`) calls `realtime.send('{}'::jsonb, 'signal', 'u:' || topic, false)` inside
   `begin … exception when others then raise warning`.
5. [x] Revoke anon `select` on `events`, drop its policy, drop `events` from `supabase_realtime` (guarded).
6. [x] Functions above; replace `vocab_tick` and `pack_update`; delete settings keys `vocab_enabled`,
   `vocab_interval_minutes`, `vocab_when_exhausted`, `vocab_last_sent_at`; `purge_old_rows` also deletes
   expired `login_codes` and `web_sessions`.
7. [x] Down script touching only this plan's objects: restore `sent_at` from the owner's state, the previous
   `vocab_tick`, `pack_update`, `record_item_event`, `purge_old_rows`, settings keys, anon grant, policy and
   publication; drop the new columns, trigger, functions and tables.
8. [x] `supabase db reset` applies cleanly; apply the down script, then the migration again. Note in
   `reports/phase-02.md` which existing pgTAP files now fail (for the owner).

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| A signal failure blocks item inserts | insert errors | Trigger body swallows errors as a warning. |
| Brute force of a 6-digit code | many wrong tries | A code lives 5 minutes and dies after 5 wrong tries; a new code needs the Mac. |
| Someone registers another person's gmail first | owner of that gmail cannot register | Accepted by the owner (no email verification); operator can delete the row. |
| More than 50 users due in one tick | users still due after a tick | `next_check_at` keeps exhausted users out; the cron runs every minute. |

## Rollback

Run the contract down script if applied, then `supabase/rollback/20261214000000_multi_user.down.sql`, then
redeploy the previous Worker. Dump restore is last resort (phase 7).
