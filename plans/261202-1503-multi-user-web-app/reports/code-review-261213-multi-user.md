# Code review: multi-user (uncommitted changes, 2026-12-13)

## Scope

- Files: `supabase/migrations/20261214000000_multi_user.sql`, `supabase/rollback/20261214000000_multi_user.down.sql`,
  `crates/worker/**` (auth, lib, account, web, items, events, supabase, vocab, packs, Cargo.toml, wrangler.toml),
  `apps/macos/**` (27 modified files plus Account.swift, VocabDisplay.swift and LoginCodeView.swift).
- Not reviewed: `web/**`, `docs/**`, `plans/**`. Pre-existing broken tests listed in the phase reports are not reported here.
- Spec: plan.md Decisions, phase 02/03/05/06 Rules, reports phase-0{2,3,5,6}.md, phase 07 deploy order.
- Checks run: `cargo check -p os-widget-worker --target wasm32-unknown-unknown` passes. Supabase docs confirm
  that `realtime.send(..., private => false)` reaches public-channel subscribers, so the Mac's `private:false` join matches.

## Overall assessment

Nothing lets user A read or change user B's data. Every client PostgREST path goes through `user_path`. Every
SQL function that takes `p_user` filters on it. Device and session tokens and codes are stored only as SHA-256.
The publish token is compared in constant time, and an empty secret never matches. Every `/api/` write is
Origin-gated, and the cookie attributes match the spec. Brute force is capped at 5 tries per live code, and
register-with-code shares that counter. Taking over an email from a second Mac needs a live code. Admin routes
check `is_owner` on every call. Every new function is `security invoker` with `search_path=''` and is granted to
`service_role` only. The one `security definer` (`events_signal`) is a trigger function with an empty search_path.
Expand/contract holds for the live Worker. Phase 7 binds the owner and inserts the owner's device before the new
Worker goes live.

There are no Critical findings. The two Medium findings are a paid-pack content leak and a way to starve the
cron through unauthenticated registration. Two design items need an owner decision.

## Critical

None.

## High

None.

## Medium

### M1. `POST /api/known` marks words of packs the user does not own, and `/api/words?filter=known` then returns their gloss (paid-content oracle). Confidence: high

- `user_mark_known` checks only that the word exists in the pack (`20261214000000_multi_user.sql:740`). It never
  checks `user_packs` ownership or `status = 'published'`.
- `web::mark_known` passes any UUID `pack_id` straight through (`crates/worker/src/web.rs:223-231`).
- `user_words('known')` joins `user_word_state` without an ownership filter. It returns `gloss`: the done
  translation in the pack's first target language, else the first source definition (`multi_user.sql:701-722`).
- Impact: a signed-in user takes the id of a priced pack from `GET /api/store` and posts a word list. That user
  reads back the translated gloss of every hit, one request per word, without "buying" the pack. Unowned packs
  also leave rows in `user_word_state`.
- Fix: in `user_mark_known`, when `p_known` is true, require
  `exists (select 1 from public.user_packs where user_id = p_user and pack_id = p_pack)` and raise `22023`
  otherwise (the Worker already maps this to 404). Unmarking can stay unrestricted. `item_mark_known` is
  unaffected, because its item was sent from an owned pack.

### M2. Unauthenticated registrations can starve `vocab_tick` for every real user. Confidence: medium

- `/account/register` creates a user for any new gmail-shaped address, with no verification and no rate limit
  (`account.rs:49-98`, `multi_user.sql:349-352`). New users have `vocab_enabled = true` and both
  `next_check_at` and `last_sent_at` null.
- `vocab_tick` processes at most 50 users per run, ordered `next_check_at nulls first, last_sent_at nulls first`
  (`multi_user.sql:1032-1040`). A never-served user (null, null) sorts ahead of every real user, all of whom have a
  `last_sent_at`.
- The cron runs `*/5` (`wrangler.toml`), not every minute as the phase 2 risk table assumes. That gives a
  capacity of 600 users per hour. A script registering more than about 600 addresses an hour pushes every real
  user out of the batch indefinitely, even though each fake user only costs one `exhausted_today`.
- The plan's non-goal ("no rate limiting beyond … Cloudflare") covers the volume. It does not cover this ordering
  that favours fake users.
- Cheap fix: add `and exists (select 1 from public.user_packs up where up.user_id = u.id and up.enabled)` to the
  due query and to the `n_not_due` count. A user with nothing enabled then never takes a slot. Optionally order by
  `last_sent_at nulls last` among the users with something to send.

### M3. One leaked sign-in code gives a permanent device that the victim cannot revoke (design; owner decision). Confidence: high

- The same 6-digit code both signs in on the web and links another Mac (`multi_user.sql:357-363`, by design).
- A device token never expires. A linked device can issue fresh codes at will (`account.rs:145-155`).
- Nothing lists or revokes other devices. The web device list is a non-goal, and `DELETE /me/device` deletes only
  the calling device (`multi_user.sql:427-433`).
- Unlinking does not end web sessions either. Sessions live 30 days and are deleted only by logout or expiry.
- Result: a code read over the shoulder during a web sign-in can be spent on `/account/register` instead. The
  attacker gets lasting access to the account's sending settings, known words and library, and only an operator
  can remove it.
- Options:
  - (a) Make `DELETE /me/device` also delete the user's `web_sessions` (cheap).
  - (b) Use separate code purposes, so a web-login code cannot link a Mac.
  - (c) Accept the risk, document it and keep the operator `delete from devices` as the remedy.

## Low

- L1. A whole-number float makes `user_update_settings` fail with 502 instead of 400. Confidence: high.
  - Values like `interval_minutes` = `60.0` pass the validation, because `numeric = trunc(numeric)`
    (`multi_user.sql:512-514`). The update then runs `(p_patch ->> 'interval_minutes')::integer`
    (`:527`), and the cast of `'60.0'` raises `22P02`, which the Worker maps to 502.
  - `pack_update` has the same problem with `price_vnd` (`:841` vs `:861`).
  - Fix: cast through numeric, for example `(p_patch -> 'interval_minutes')::numeric::integer`.
- L2. A Mac 401 can delete a token that was just saved. Confidence: medium.
  - The engine's 401 handler deletes the Keychain item unconditionally (`SyncEngine.swift:216-219`,
    `SyncWiring.swift:106`). Suppose a round gets a 401 for an old token while `SettingsModel.link()` saves the new
    one (`SettingsWindow.swift:176-187`). The late 401 then deletes the new token, and the server keeps an orphan
    device.
  - In the same way, a round with a still-valid old token that finishes after `clearAccount()` can call
    `replaceAll` or `setAccount` with the old account's data.
  - The window is small: it needs "not linked" in the UI while a token still exists.
  - Fix: capture the token at the start of the round, and delete only if the Keychain still holds that value.
- L3. Any non-200 from `GET /me` fails the whole round. `refreshAccountIfDue` throws (`SyncEngine.swift:279-281`),
  and `accountDue` stays true. A Worker without `/me` (404) or a broken `/me` therefore opens the circuit and
  blocks event sync. Phase 7 installs the app after the Worker, so this matters only for a wrong order or a
  rollback. Consider logging a non-401 failure of `/me` instead of failing the round.
- L4. Timezone flip-flop. The web library PATCHes the browser's zone and the Mac PATCHes `TimeZone.current` on
  every `/me`, which runs about every 6 hours. The same place can appear under two names (for example
  `Asia/Saigon` from the web and `Asia/Ho_Chi_Minh` from macOS), so the two keep overwriting each other. Each write
  also clears `next_check_at`. This is harmless but noisy. Consider comparing canonical names, or letting only the
  Mac set the timezone.
- L5. Until the contract migration, two users who get the same word in the same UTC minute collide on the global
  `unique (dedupe_key)`. The second user gets `duplicate` and waits a full cron period (5 minutes). Already
  documented (phase 2 deviation 1). Noted only because it gets more likely with "never-sent first" ordering on a
  shared pack.
- L6. The cookie name has no `__Host-` prefix. It is not exploitable on `workers.dev`, which is on the Public
  Suffix List, but `__Host-wu_session` would pin the cookie to the origin if a custom domain is used later.

## Verified non-issues (checked, no action)

- Scoping:
  - `items.rs` and `events.rs` build every read, update and embed through `user_path`, including the `GET /items`
    seq read and the dedupe lookup.
  - `item_mark_known` filters `i.user_id = p_user`.
  - `store_*`, `user_*` and `vocab_tick_user` all take the user from the resolved caller, never from the body.
- Auth:
  - The credential kind must match the route (403 otherwise).
  - An invalid bearer header never falls back to the cookie.
  - Login and register are routed before auth. Login still gets the Origin check, and register is bearer-free and
    not cookie-authenticated.
- Codes:
  - Codes come from rejection sampling with `LIMIT = u32::MAX - u32::MAX % 10^6`.
  - The code row is checked under `for update`, so concurrent guesses are serialized.
  - The fifth failure deletes the code, and an expired code is deleted.
  - There is only one live code per user (primary key `user_id`).
  - Every failure returns the same 400 `invalid_code`.
- Owner takeover via register: `owner_bind` and the owner device insert run in phase 7 step 4, before the new
  Worker deploys in step 5, so nobody can claim the owner's gmail through register first.
- Migration:
  - The backfill and the temporary owner default run inside a `lock … exclusive` block.
  - The old `unique (dedupe_key)` is kept for the live Worker.
  - No other function references the dropped `pack_words.sent_at`; only the replaced `vocab_tick` did.
  - The anon grant, the policy and the publication are removed as the spec requires.
  - Grants: `revoke … from public, anon, authenticated` plus `grant … to service_role` on every new function.
- `vocab_tick_user`:
  - The day start is `date_trunc('day', p_now at time zone tz) at time zone tz`.
  - Known words and words sent today are excluded.
  - When nothing is left, `next_check_at` is set to the next local midnight.
  - Settings, timezone, pack and unmark changes clear `next_check_at`.
- Down script: restores the four functions verbatim, `sent_at` from the owner state, the settings keys, the
  grant, the policy and the publication. Phase 2 checked this with a schema dump diff.
- Mac:
  - A 401 deletes the Keychain token and the stored account.
  - `/me` stores the Supabase values before `setAccount`, so Realtime has its URL and key when the topic arrives.
  - The topic is read before every connect, and a topic change restarts Realtime.
  - The broadcast classifier matches `payload.event == "signal"` on the joined topic.
  - `.known` outcomes: 404 → rejected/failed, 401/403 → stop, other statuses as before. Neither read nor delete
    replaces a `.known` action.
  - Translation lookup lowercases the language code, which matches the DB's `^[a-z]{2,3}$` codes. A translation
    with a different meaning count is dropped.

## Recommended actions

1. M1: add the ownership check to `user_mark_known` for `p_known = true`.
2. M2: exclude users with no enabled pack from the `vocab_tick` due set and the `not_due` count.
3. M3: owner decision. At least delete the user's web sessions on `DELETE /me/device`, or document the risk.
4. L1: cast through numeric in `user_update_settings` and `pack_update`.
5. L2 and L3: optional hardening of the Mac sync.

## Unresolved questions

- M3: should one code be able to both sign in on the web and link a Mac, given that nobody can revoke devices?
- M2: is a cron period of `*/5` intended? The phase 2 risk table assumes every minute.

Status: DONE_WITH_CONCERNS
Summary: No path for cross-user access or auth bypass was found, and the migration, Worker and Mac match the spec. Two Medium fixes are needed: an unowned pack's glosses leak through known words, and fake registrations can starve the vocab cron. One design risk needs an owner decision: a leaked code gives a device that cannot be revoked.

## Resolution (controller, 2026-12-13)

- M1 fixed: `user_mark_known` refuses to mark a word known (22023) unless the user owns the pack;
  `item_mark_known` upserts directly, since the card already delivered the word.
- M2 fixed: `vocab_tick` (due list and `not_due` count) leaves out users with no enabled pack. The 5-minute cron
  predates this plan and stays.
- M3 owner decision: `device_delete` also deletes the account's web sessions. Operator removal of an unknown
  device goes into the phase 7 setup guide.
- L1 fixed: `interval_minutes` and `price_vnd` cast through `numeric`, so `60.0` is accepted.
- L2–L6 accepted as noted.
