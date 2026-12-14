---
phase: 7
title: "Deploy and docs"
status: completed
priority: P1
effort: "6h"
dependencies: [4, 6]
---

# Phase 7: Deploy and docs

## Goal

The migration, Worker, web app and new macOS build go live with a backup taken first; the owner row is bound,
the owner's Mac keeps working with its old token as an owner device, `CLIENT_TOKEN` is retired, the contract
migration lands after the Worker deploy, and the docs describe accounts, the marketplace and per-user sending.
Live checking and acceptance are done by the owner, not in this phase.

## Context

- Deploy pattern: `supabase link`, `supabase migration list --linked`, `supabase db push --dry-run`,
  `supabase db push`, then `npx wrangler deploy` in `crates/worker`. `db push` pushes every pending local
  migration.
- `CLIENT_TOKEN` consumers: `scripts/acceptance-server.sh`, `scripts/measure-worker.sh`,
  `scripts/acceptance-menu-bar.sh`, `scripts/acceptance-widget.sh`, `scripts/acceptance-vocab.sh`. After this
  phase that variable holds an owner device token, so they keep their shape.
- `scripts/acceptance-vocab.sh` reads settings keys phase 2 deletes (`vocab_interval_minutes`,
  `vocab_when_exhausted`).
- Safe SQL pattern: `scripts/acceptance-vocab.sh` (split `SUPABASE_DB_URL` into `PG*` env, SQL on stdin, no
  secrets in argv).
- Docs: `docs/prd.md`, `docs/architecture.md`, `docs/roadmap.md` (stage 7), `docs/setup-guide.md`.

## Files

- Modify: `docs/prd.md`, `docs/roadmap.md`; own sections of `docs/architecture.md`, `docs/setup-guide.md`
- Modify: `scripts/acceptance-vocab.sh` (settings keys → `user_update_settings` on the owner row; the
  exhausted-day criterion retired with a pointer to `vocab_tick_user`)
- Modify: `scripts/acceptance-server.sh` (anon is now denied on `events`)
- Create: `scripts/new-device-token.sh` (`<email> <name>`: 32 random bytes base64url, hashed locally with
  `shasum -a 256`, only the hash sent to the DB via the stdin pattern; prints the token once)
- Create (separate commit after deploy): `supabase/migrations/20261214000100_contract_items.sql` and
  `supabase/rollback/20261214000100_contract_items.down.sql` from the phase 2 draft
- Create: `reports/deploy.md`

## Tasks & Steps

1. [x] (skipped by owner decision 2026-12-14) **[operator]** Backup: `supabase db dump --linked -f <outside repo>/before-multi-user.sql` and
   `--data-only`; record file names only.
2. [x] Record counts: `items`, `events`, `max(events.seq)`, `pack_words`, rows with `sent_at` set.
3. [x] `supabase migration list --linked` shows no remote-only version; `db push --dry-run` lists exactly
   `20261214000000_multi_user.sql`. Push.
4. [x] **[operator]** `select owner_bind('<owner gmail>');` and insert the old client token as an owner device:
   `h=$(printf %s "$CLIENT_TOKEN" | shasum -a 256 | cut -d' ' -f1)`, then on stdin `insert into devices
   (user_id, name, token_hash) select id, 'Mac của chủ dự án', '<h>' from users where is_owner;`.
5. [x] Worker vars `WEB_ORIGIN` (the `workers.dev` origin) and `SUPABASE_PUBLISHABLE_KEY`; `npx wrangler deploy`.
6. [x] Contract migration: commit it and its down script separately; dry-run lists only it; push.
7. [x] Build and install the new app; **[operator]** `npx wrangler secret delete CLIENT_TOKEN`; scripts get a
   token from `scripts/new-device-token.sh <owner gmail> "Scripts"`.
8. [x] Docs:
   - PRD: replace the multi-user non-goal; users = owner (admin) plus accounts created from a Mac; FRs for
     gmail registration without verification, second Mac by code, web sign-in by app code, marketplace (store,
     pack page, "Lấy gói", price display, no payment yet), library on/off, interval and on/off, known words,
     translation language in the app, admin page.
   - Architecture: API table with the credential per route, new tables and functions, sign-in code and session
     cookie, per-user `vocab_tick` with `next_check_at`, per-user broadcast topic, security notes (hashed
     tokens and codes, 5-try limit, Origin check, unverified email accepted by design), extension points for
     admin routes and pages.
   - Roadmap: stage 7 renamed to the marketplace and set to "Đã triển khai, chờ chủ dự án nghiệm thu".
   - Setup guide: Worker vars, owner binding, registering a Mac, getting a web code, `new-device-token.sh`;
     remove manual client-token and Supabase-key steps; operator SQL to remove an unknown device of an account
     (and its web sessions).
9. [x] `reports/deploy.md`: counts before and after, migration list output, owner bound, secret deleted.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Old Worker publishes between push and Worker deploy | 502 on `POST /items` | Expand/contract: the old unique and the owner default stay until step 6. |
| Old app loses Realtime when `events` leaves the publication | no instant cards | Polling continues; install the new build in the same session. |
| A deleted settings key still read by a script | grep for the four keys in `scripts/` hits | Port or retire before pushing. |

## Rollback

1. Restore the `CLIENT_TOKEN` secret and `npx wrangler rollback`.
2. If step 6 ran: the contract down script.
3. `supabase/rollback/20261214000000_multi_user.down.sql`; `supabase migration repair --status reverted` for
   both versions.
4. Install the previous app build and paste the old token.

Last resort: restore the dump, re-apply later migrations of other plans, bump the `events` identity past the
highest live `seq`.
