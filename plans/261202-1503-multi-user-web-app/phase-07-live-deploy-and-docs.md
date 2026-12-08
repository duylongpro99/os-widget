---
phase: 7
title: "Live migration, deploy and docs"
status: pending
priority: P1
effort: "6h"
dependencies: [4, 6]
---

# Phase 7: Live migration, deploy and docs

## Goal

The migration, Worker, web app and new macOS build run live with a backup taken first and rehearsed down
scripts ready; the owner row is bound, the owner's Mac is linked with a device token, the old `CLIENT_TOKEN` is
retired, the contract migration lands after the Worker deploy, and the docs describe the multi-user system.

## Context

- Deploy pattern: `supabase link`, `supabase migration list --linked`, `supabase db push --dry-run`,
  `supabase db push`, then `npx wrangler deploy` in `crates/worker` (schema plan phase 3). `db push` pushes
  every pending local migration; there is no single-version push.
- <!-- Updated: Red Team 2026-12-02 - all CLIENT_TOKEN consumers -->
  `CLIENT_TOKEN` consumers (5): `scripts/acceptance-server.sh:25`, `scripts/measure-worker.sh:18`,
  `scripts/acceptance-menu-bar.sh:33`, `scripts/acceptance-widget.sh:220`, `scripts/acceptance-vocab.sh:20`.
  After this phase that variable holds a device token of the owner, so they keep working unchanged except
  where noted below.
- <!-- Updated: Red Team 2026-12-02 - deleted settings keys in scripts -->
  `scripts/acceptance-vocab.sh` reads and writes settings keys this plan deletes: `vocab_interval_minutes`
  (criterion 4, `:212-232`) and `vocab_when_exhausted` (criterion 5, `:273-279`).
- Safe SQL pattern: `scripts/acceptance-vocab.sh:28-30`, `:83-99` (split `SUPABASE_DB_URL` into `PG*` env, no
  secrets in argv).
- Docs to change: `docs/prd.md` §3 line 22 ("Nhiều người dùng, tài khoản, phân quyền"), §4, §6 (new FRs after
  FR-27), NFR-4; `docs/architecture.md` §4.1, §4.3, §4.4 (sender part only), §5, §6, §7, §8; `docs/roadmap.md`;
  `docs/setup-guide.md` §1 "Cấu hình app", §2 "Token". The setup guide's "migrations and backup" section is
  owned by the schema plan; link to it.

## Files

- Modify: `docs/prd.md`, `docs/roadmap.md` (owned)
- Modify: `docs/architecture.md`, `docs/setup-guide.md` (own sections only; the pipeline and schema plans edit
  theirs)
- Modify: `scripts/acceptance-server.sh` (check 6 at lines 13 and 53: the anon key is now denied on `events`)
- Modify (shared file: the pipeline plan edits its ingest criteria in parallel; whichever merges second rebases):
  `scripts/acceptance-vocab.sh`: criterion 4 ported to the owner's `users.interval_minutes` (same
  5 → 15 → restore flow, through `user_update_settings`); criterion 5 retired with a message pointing to
  `scripts/acceptance-multi-user.sh day` (`exhausted_today` replaces `vocab_when_exhausted`)
- Create: `scripts/new-device-token.sh` (`<owner|clerk-user-id> <name>`: generates 32 random bytes base64url,
  hashes locally with `shasum -a 256`, sends **only the hash** to the DB; connection via `PG*` env split as in
  `acceptance-vocab.sh:83-99`; SQL on stdin; prints the token once to stdout)
  <!-- Updated: Red Team 2026-12-02 - no secrets in argv -->
- Create (step 7, separate commit): `supabase/migrations/20261204000100_contract_items.sql` and
  `supabase/rollback/20261204000100_contract_items.down.sql` from the phase 2 draft
- Create: `plans/261202-1503-multi-user-web-app/reports/deploy.md`

## Tasks & Steps

1. [ ] **[operator]** Backup: `supabase db dump --linked -f <outside repo>/before-multi-user.sql` and
   `--data-only`; record file names only.
2. [ ] Record counts: `items`, `events`, `max(events.seq)`, `pack_words`, rows with `pack_words.sent_at` set.
3. [ ] <!-- Updated: Red Team 2026-12-02 - parallel worktree gate -->
   Merge `main` into this worktree. Gate: `supabase migration list --linked` shows **no remote-only version**.
   If the pipeline's `20261205*` is already live, rehearse the live order locally first: stack at
   `20261203`, apply `20261205*`, then `20261204000000` (`supabase db reset` on a branch that orders them so,
   or `migration up` stepwise) and run `supabase test db`; push with `--include-all`.
4. [ ] `grep -rn "vocab_enabled\|vocab_interval_minutes\|vocab_when_exhausted\|vocab_last_sent_at" scripts/`
   shows only the ported/retired places in `acceptance-vocab.sh`.
5. [ ] **[operator]** Worker vars/secrets: `WEB_ORIGIN` (the `workers.dev` origin), `CLERK_ISSUER`,
   `CLERK_KID`, `CLERK_PEM_PUBLIC_KEY`, `ADMIN_EMAIL`, `SUPABASE_PUBLISHABLE_KEY` (vars in `wrangler.toml`;
   `ADMIN_EMAIL` may be a secret). Add the origin to the Clerk dev instance.
6. [ ] <!-- Updated: Red Team 2026-12-02 - dry-run expects one file -->
   `supabase db push --dry-run` lists exactly `20261204000000_multi_user.sql` (plus pipeline files only in the
   step 3 case); the contract migration is not in the branch yet. Push. Check counts equal step 2, every row
   owned by the owner, both uniques present, anon denied on `events`, `events` absent from the publication.
7. [ ] **[operator]** Turn the old client token into an owner device, hashing locally:
   `h=$(printf %s "$CLIENT_TOKEN" | shasum -a 256 | cut -d' ' -f1)`, then with the `PG*` env split
   (`acceptance-vocab.sh:83-99`) feed on stdin: `insert into devices (user_id, name, token_hash) select id,
   'Token client cũ', '<h>' from users where is_owner;`. Neither the token nor the DB URL appears in argv.
   <!-- Updated: Red Team 2026-12-02 - local hash, SQL on stdin -->
8. [ ] `npx wrangler deploy`; old-Worker-to-new-Worker switch verified by `scripts/acceptance-server.sh` with
   `CLIENT_TOKEN` (now a device token).
9. [ ] Contract: commit `20261204000100_contract_items.sql` + its down script as a separate commit; dry-run lists
   only it; push; publish one item with the publish token → owner; `POST /items` with a repeated
   `dedupe_key` → 200.
10. [ ] <!-- Updated: Red Team 2026-12-02 - operator owner binding -->
    Owner binding: the owner signs in on the web once (creates a plain row); read the observed `sub` from
    `GET /api/me` or the Clerk dashboard; **[operator]** run `select owner_bind('<sub>');` via the stdin
    pattern; reload the web page: the admin link appears.
11. [ ] Build and install the new app (setup guide §1). Settings: Worker URL only; link the Mac; existing items
    appear. Revoke "Token client cũ" on the web; **[operator]** `npx wrangler secret delete CLIENT_TOKEN`.
    For scripts, **[operator]** runs `scripts/new-device-token.sh owner "Scripts" > <outside repo>/scripts-token`
    and exports it as `CLIENT_TOKEN` when running acceptance scripts.
12. [ ] Next due tick logs `vocab.tick status=sent sent=1`; the card renders.
13. [ ] Docs:
    - PRD: replace the multi-user non-goal; §4 users = owner (admin) plus signed-in users; FR-28 Google sign-in
      via Clerk; FR-29 admin = bound owner with verified email, 403 otherwise; FR-30 device link and unlink;
      FR-31 per-user items and signals; FR-32 packs on/off, interval, on/off; FR-33 no repeat per local day,
      `exhausted_today`; FR-34 known words; FR-35 translation language "Theo máy" or specific with fallback;
      update FR-24..27, FR-19, NFR-4.
    - Architecture: API table (credential per route), users/devices/link tables and functions, per-user
      `vocab_tick` with `next_check_at` (replace sender steps), sync §5 with the broadcast topic and topic
      rotation on revoke, security §7 (device tokens hashed, Clerk JWT, secret topic is capability-by-secret),
      limits §8 (measured CPU from phases 1 and 8), and an "Extension points" note for admin routes and pages.
    - Roadmap: new stage "Nhiều người dùng" with results after phase 8.
    - Setup guide: Clerk dev setup (phase 1 list), Worker vars, owner binding, linking the app (Worker URL
      only), retiring tokens, `new-device-token.sh`; remove manual client-token steps; link to the schema
      plan's "migrations and backup" section instead of repeating it.

## Verification

- `reports/deploy.md`: counts before/after, migration list output, script output, tick log line, owner bound,
  revoke and secret deletion done.
- Every doc claim checked against the migration and the code; links resolve.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| <!-- Updated: Red Team 2026-12-02 - deploy window --> Old Worker publishes between push and Worker deploy | 502 on `POST /items` | Expand/contract: `unique (dedupe_key)` and the owner default stay until step 9; rehearsed with the old Worker build in phase 2. |
| Old app loses Realtime when `events` leaves the publication | no instant cards | Polling continues; install the new build in the same session (step 11). |
| Pipeline migrations live with later timestamps, or a remote-only version exists | `migration list` gate fails | Merge `main`; rehearse the live order; push with `--include-all` (step 3). |
| Owner signs in with a different Google account | admin link missing | `owner_bind` raises on a wrong rebinding; operator checks the `sub` before running it. |
| A deleted settings key still read by a script | step 4 grep hits | Port or retire before pushing. |

## Rollback

<!-- Updated: Red Team 2026-12-02 - down scripts first, dump last -->
1. Restore the `CLIENT_TOKEN` secret and `npx wrangler rollback` to the previous Worker version.
2. If step 9 ran: `supabase/rollback/20261204000100_contract_items.down.sql`.
3. `supabase/rollback/20261204000000_multi_user.down.sql` (touches only this plan's objects; rehearsed in
   phase 2); remove the two versions from `supabase_migrations.schema_migrations` with
   `supabase migration repair --status reverted`.
4. Install the previous app build and paste the old token.

Last resort only, when the down script fails: restore the dump, then re-apply every other plan's migration
applied after the dump, bump the `events` identity past the highest live `seq` seen after the dump
(`alter table events alter column seq restart with <max+1>`), and never reset `translation_quota` (the
pipeline's counters must not go back, or free tiers could be exceeded).
