# Phase 2 report: per-user schema

Date: 2026-12-13. Status: done. Nothing committed.

## Built

- `supabase/migrations/20261214000000_multi_user.sql` (expand only)
  - Tables `users`, `devices`, `login_codes`, `web_sessions`, `user_packs`, `user_word_state` exactly as the
    phase file's Schema section. `language_packs` gains `description` and `price_vnd`. For each new table:
    `revoke all from anon, authenticated` and RLS on with no policies.
  - The owner row (email null) takes `vocab_enabled`, `vocab_interval_minutes` (clamped to 5..1440; a wrong
    type falls back to 60) and `vocab_last_sent_at` (unreadable means null) from `settings`. It owns and
    enables every published pack.
  - `items.user_id` (FK, cascade) is backfilled to the owner, then gets a temporary default equal to the
    owner id (set with `execute format`), then `not null`. `items.vocab_pack_id` and `items.vocab_word` are
    backfilled for `vocab`/`vocab-cron` items. `events.user_id` is backfilled through `items`, falling back
    to the owner, then `not null`. New: `unique (user_id, dedupe_key)` (`items_user_id_dedupe_key_key`)
    next to the old `items_dedupe_key_key`, and the index `events_user_seq (user_id, seq)`.
  - The owner's `user_word_state` is seeded from `pack_words.sent_at`. Then the index `pack_words_sent_at`
    and the column are dropped.
  - `record_item_event` writes `user_id`. The trigger `events_signal` (`after insert`, `security definer`,
    `search_path = ''`) calls `realtime.send('{}', 'signal', 'u:' || topic, false)` and turns any error
    into a warning.
  - The anon `select` on `events` is revoked, its policy is dropped, and `events` is removed from
    `supabase_realtime` (only if it is in the publication).
  - Every function in the Functions table is created as `security invoker`, with `search_path = ''`, and
    execute is granted to `service_role` only. `pack_update`, `vocab_tick`, `record_item_event` and
    `purge_old_rows` are replaced in place, so they keep their grants. The settings keys `vocab_enabled`,
    `vocab_interval_minutes`, `vocab_when_exhausted` and `vocab_last_sent_at` are deleted. `purge_old_rows`
    also deletes expired `login_codes` and `web_sessions`.
- `supabase/rollback/20261214000000_multi_user.down.sql` restores the previous state. The bodies of
  `record_item_event`, `purge_old_rows`, `pack_update` and `vocab_tick` are copied verbatim from the earlier
  migrations by line range; only `create function` becomes `create or replace function`. It also restores
  `pack_words.sent_at` from the owner's state, the four settings keys from the owner row, and the anon
  grant, the policy and the publication. It drops everything this migration added and deletes the
  migration's history row.
- `reports/contract-items-draft.sql` drafts the contract migration (`items.user_id` drop default, drop
  `items_dedupe_key_key`) and its down script, separated by section markers. Phase 7 commits them.

### Shapes the Worker (phase 3) can rely on

| Function | Returns |
|---|---|
| `account_register` | `{user_id, created, signal_topic}` or `{error: "email_taken" \| "invalid_code"}` |
| `store_list(p_user)` | `[{id, slug, name, source_lang, target_langs, description, price_vnd, counts, owned, enabled}]`, ordered by name |
| `store_pack(p_user, p_slug)` | the same fields plus `sources` and `samples` (up to 6 bodies), or null |
| `user_words(p_user, p_filter)` | `[{pack_id, pack_name, word, text, definition, last_sent_at, known_at}]`, newest first |
| `admin_users()` | `[{id, email, is_owner, created_at, devices, packs, last_sent_at}]` |
| `vocab_tick()` | `{status: "ok", sent, exhausted_today, not_due, warnings}` |
| `vocab_tick_user(p_user, p_now)` | `{status: "sent", word, pack_id, item_id, warnings}`, `{status: "exhausted_today", next_check_at, warnings}` or `{status: "duplicate", word, warnings}` |

Bad input to `user_update_settings`, `user_set_pack` (pack not owned), `user_words` (unknown filter),
`user_mark_known` (word not in the pack) and `pack_update` raises `22023`. An unknown user in
`user_update_settings` or `vocab_tick_user` raises `P0002`. `login_code_check` returns null for every
failure: wrong email, wrong code, expired code, or a code used up.

## Deviations from the phase file and why

1. **`vocab_tick_user` inserts with `on conflict do nothing` and no conflict target.** The phase file implies
   a target of `(user_id, dedupe_key)`. Until the contract migration runs, the global
   `unique (dedupe_key)` still exists. If two users get the same word in the same minute, the second insert
   raised `23505` and aborted the whole tick for every user (the smoke run hit this). With no target, that
   user gets `duplicate` and is tried again on the next tick.
2. **`account_register` also returns `signal_topic`.** `/account/register` must answer with
   `signal_topic`; returning it here saves the Worker a second query.
3. **`vocab_tick` returns `status: "ok"` every time.** The phase file does not list the possible statuses,
   and the counts carry the real information. `not_due` counts the users that have sending on and are not
   due, counted before anything is sent.
4. **`vocab_tick_user` does not check whether the user is due.** Only `vocab_tick` decides that. After a
   send it sets `users.last_sent_at` and clears `next_check_at`.
5. **The `items.vocab_*` backfill when a word is in several packs** picks the pack with the most recent
   `sent_at`. The phase file only says "the pack that holds the word".
6. **The down script deletes the items and events of every user other than the owner.** The old schema has
   no user, so those items would otherwise reach the owner's Mac. `vocab_when_exhausted` comes back as its
   default `"rotate"`, because the migration deletes the old value. Both are written in the script's header.
7. **The `lock table` on `items` and `events` sits inside the backfill `do` block.** As a separate statement
   it failed under `supabase db reset` with `25P01` ("LOCK TABLE can only be used in transaction blocks").
   The earlier `language_packs` migration uses the same pattern.
8. **Extra indexes on foreign keys:** `devices_user`, `web_sessions_user`, `user_packs_pack`,
   `user_word_state_pack_word`. They keep cascades and per-user lookups off sequential scans.
9. **The owner's `timezone` is `UTC`, the column default.** Nothing old records a timezone. The owner sets
   `Asia/Saigon` on the web, or the operator runs one `update`. Until then, the owner's "local day" for
   not repeating a word is the UTC day.

## Verification evidence (local stack)

- The stack was **not running** at the start. I started it, and stopped it at the end. A plain
  `supabase start` failed its health checks (analytics, vector, realtime and studio were unhealthy) and
  stopped its containers. What worked was
  `supabase start -x studio,vector,logflare,imgproxy,edge-runtime --ignore-health-check`. Two
  `supabase db reset` runs failed with transient container or connection errors and passed when retried
  unchanged.
- **Backfill on real old-shape data.** I reset to `20261213000000`, seeded three words (`apple` with
  `sent_at`), an interval of 3, a `vocab_last_sent_at`, and two items (one vocab-cron) plus a read, then
  applied the migration with `psql -1`. Results: the owner has interval 5 (clamped) and `last_sent_at` from
  settings; `user_packs` has the english pack; `user_word_state` has `apple`; the vocab item got
  `vocab_word = apple` and its pack; all three events got `user_id`; only `vocab_priority` and
  `vocab_item_ttl_seconds` remain in settings; and `items.user_id` defaults to the owner id.
- **The old Worker path still works.** An insert without `user_id` using `on conflict (dedupe_key)`
  succeeded and the item belongs to the owner. A row appeared in `realtime.messages` on topic `u:<topic>`.
- **A signal failure does not block the write.** As `supabase_admin`, inside a transaction that was rolled
  back, I renamed `realtime.send` and inserted an item. The item was inserted and
  `WARNING: events_signal failed for event 3: function realtime.send(...) does not exist` was logged.
- **`supabase db reset` applies all six migrations cleanly.**
- **The down script brings back the old schema exactly.** After the down script, a
  `pg_dump --schema-only -n public -n realtime` plus the `pg_publication_tables` list is **identical** to
  the same dump of a database reset to `20261213000000`. That covers grants, the policy, the publication,
  `pack_words.sent_at` and its index, and every function body. The old `vocab_tick` runs and returns
  `sent` with the seeded words and `empty` on an empty store; `purge_old_rows` and `pack_update` run too.
- **Reset, down, re-apply.** After a full reset: down OK, then `psql -1 -f` of the migration OK, then
  `vocab_tick()` returns `ok`. Applied by hand like this, the migration adds no row to
  `supabase_migrations.schema_migrations`, which is expected.
- **Contract draft.** Applying its migration section removed the default and `items_dedupe_key_key`.
  Applying its down section restored both.
- **Smoke run on a fresh reset, as `service_role`:**
  - `account_register`: a new email returns `created: true`; a known email without a code returns
    `email_taken`; a wrong code returns `invalid_code`; a valid code from `login_code_issue` returns
    `created: false` and adds the second device; the bound owner's email returns `email_taken`.
  - `login_code_check`: after 4 wrong tries `failed = 4`; the 5th deletes the code, and the right code then
    returns null; a correct code returns the user and deletes the code; an expired code returns null.
  - `device_user` and `device_delete` work. `owner_bind` works, binding the same email again is a no-op, and
    a different email raises.
  - Web sessions: start, read, end, and read again returns null.
  - `user_update_settings` accepts `Asia/Saigon` and 5. It raises `22023` for `Mars/Base` and for 4.
  - `store_list` lists the 2 published packs with their price; `store_pack` returns samples; a draft pack
    returns null.
  - `user_acquire_pack` returns `ok`, `not_for_sale`, `not_found`, and `ok` again for an owned pack.
  - `user_set_pack` raises `22023` on a pack the user does not own.
  - `vocab_tick` sent to 2 users (owner and new user); the next tick reports `not_due: 2`. `vocab_tick_user`
    returned `duplicate` while the owner held the same key in that minute (see deviation 1).
  - `user_words` (recent and known), `item_mark_known` (true for the user's card, false for an unknown id),
    unmark through `user_mark_known` with `'ONE '`, `admin_users`, `pack_update` with `price_vnd` and
    `description`, a negative price raising `22023`, and `purge_old_rows` all work.
  - The anon role is denied execute on `store_list` and select on `events`.

## Existing pgTAP files that now fail (`supabase test db`, not fixed)

| File | Result | Why |
|---|---|---|
| `supabase/tests/vocab_tick.test.sql` | 49 of 53 fail, aborts at line 121 | The whole file tests the global `vocab_tick` (statuses `sent`, `empty`, `not_due`, `exhausted`, `disabled`, rotation), the deleted settings keys, and `pack_words.sent_at`. |
| `supabase/tests/language_packs.test.sql` | tests 33, 35, 36, 37 fail, aborts at line 297 (37 of 49 run) | Its `vocab_tick` sections expect `empty` and `sent` and update `pack_words.sent_at`. |
| `supabase/tests/pack_import.test.sql` | tests 51 and 53 fail | It expects `vocab_tick() ->> 'status' = 'sent'` and the item summary of the global sender. |
| `supabase/tests/pack_import_fixtures.test.sql` | passes | — |

## Unresolved questions

- Should the owner's `timezone` be seeded as `Asia/Saigon` rather than the column default `UTC`? This is
  deviation 9. It is a one-line change in the owner seed if wanted.

## Follow-up after the design kit (2026-12-13)

The design kit needed two shapes the first draft did not give, so the migration changed before any deploy:

- `store_list` and `store_pack` return `counts` from a new `store_counts(pack)`: `{total, kinds: {word,
  phrase, idiom, collocation}}`, done words only, an entry without `kind` counted as a word. The admin pages
  keep `pack_counts()`.
- `user_words` rows are `{pack_id, source_lang, word, gloss, sent_at, known_at}`; `gloss` is the done gloss of
  the pack's first target language, else the first source definition.

Checked on the local database: `supabase db reset`, the down script and a re-apply (both run with `psql -1`,
since the down script takes a table lock), and a smoke run with two words (one idiom, one word with a `vi`
gloss) giving the expected counts and glosses.
