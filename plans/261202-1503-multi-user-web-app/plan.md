---
title: "Multi-user web app"
description: "Clerk (Google) sign-in, a same-origin web app, device linking for the macOS app, per-user items, signals and vocab sending with known words, and translation display chosen per user."
status: pending
priority: P1
effort: 65h
branch: main
tags: [feature, backend, database, frontend, macos, auth]
blockedBy: [261202-1450-language-pack-schema]
blocks: []
created: 2026-12-02
---

# Multi-user web app

## Overview

Plan 2a of 3. Contract: [brainstorm](../reports/brainstorm-261202-1525-multi-user-language-packs.md) ("Chia thành
ba plan", acceptance criteria 1-5 and 8). Facts: [scout](../reports/scout-261202-2146-multi-user-baseline.md),
[auth and Realtime research](../reports/researcher-261202-2146-clerk-auth-realtime.md). Builds on the pack data
contract of [language-pack-schema](../261202-1450-language-pack-schema/plan.md); runs in parallel with the
pipeline plan in another worktree.

## Outcome

Anyone with a Google account signs in at the Worker's own origin, enables packs, picks a translation language,
interval and on/off, manages known words and devices, and links their Mac from the app without pasting a token.
Each user receives only their own items and Realtime signals, at their own interval, never the same word twice
in a local day and never a known word. The owner's email sees a read-only admin page; anyone else gets 403.

## Decisions (accepted, not re-opened)

- Clerk **development** instance, Google only; production (own domain, own Google OAuth client) is phase 9,
  operator-gated and may stay pending.
<!-- Updated: Red Team 2026-12-02 - admin = bound owner + verified email -->
- Admin = the bound owner row (`is_owner`, bound by an operator SQL step with the observed `sub`) AND
  `email_verified === true` AND `email` equal to `ADMIN_EMAIL`. A missing `email_verified` claim stops phase 1.
- Session JWT verified in Rust via WebCrypto (`web-sys` SubtleCrypto), PEM key in a Worker var, imported once
  per isolate; checks `alg`, `kid`, `exp`, `nbf`, `azp`, `iss`. Phase 1 is a CPU spike with a stop gate.
- Web app = static files in `web/`, served by the same Worker through Workers Static Assets; Clerk JS from CDN;
  no framework; Vietnamese UI.
- Device link: `ASWebAuthenticationSession` → `/link.html` → "Liên kết máy Mac này?" → `whatsup://link?code=…`
  (5-minute one-time code, PKCE S256) → `POST /link/redeem` → 256-bit device token, SHA-256 hex in `devices`,
  kept in `KeychainTokenStore`. Manual token entry leaves Settings.
<!-- Updated: Red Team 2026-12-02 - owner decision: /me returns Supabase config -->
- Owner decision (validation): `GET /me` also returns the Supabase URL and publishable key; Settings asks only
  for the Worker URL plus "Liên kết tài khoản".
- `items` and `events` get `user_id`; `dedupe_key` unique per user; publish token writes as the owner user.
  The old `CLIENT_TOKEN` becomes one owner device row, revoked after the owner links the Mac.
<!-- Updated: Red Team 2026-12-02 - expand/contract deploy -->
- Expand/contract: the first migration only adds (composite unique, temporary default); a post-deploy
  migration, committed only after the new Worker is live, drops the old unique and the default.
- Realtime: trigger on `events` → `realtime.send` (public) to the user's secret `signal_topic`; anon loses
  `events`; table leaves the publication. Payload ignored; the app fetches through the Worker.
- Per-user `vocab_tick`; `pack_words.sent_at` dropped (assigned to this plan by the schema contract).
- Item body = `pack_word_body(pack_id, word)` with every translation; the app chooses by `translation_lang`.
<!-- Updated: Red Team 2026-12-02 - schema contract change -->
  Schema-plan contract: stored entries never carry caller-supplied `translations` (stripped on write); each
  translation may carry `provider`, shown as "Dịch bởi <provider>".
- Planner choices: new users start with every published pack enabled; `system` uses only the first
  `Locale.preferredLanguages` entry; "Đã thuộc" from the app is a queued action on the item id.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [Clerk dev instance and JWT verify spike](./phase-01-clerk-jwt-spike.md) | Pending | schema plan done |
| 2 | [Per-user schema and SQL tests](./phase-02-per-user-schema.md) | Pending | 1 |
| 3 | [Worker auth and per-user API](./phase-03-worker-auth-and-api.md) | Pending | 1, 2 |
| 4 | [Web app](./phase-04-web-app.md) | Pending | 3 |
| 5 | [macOS account link and per-user signal](./phase-05-macos-account-link.md) | Pending | 3 |
| 6 | [macOS translations and known words](./phase-06-macos-translations-and-known.md) | Pending | 5 |
| 7 | [Live migration, deploy and docs](./phase-07-live-deploy-and-docs.md) | Pending | 4, 6 |
| 8 | [Live acceptance](./phase-08-live-acceptance.md) | Pending | 7 |
| 9 | [Clerk production instance (operator-gated)](./phase-09-clerk-production.md) | Pending | 8 + owned domain |

Phase 4 (`web/`) and phase 5 (`apps/macos/`) touch disjoint files and can run in parallel. Phase 6 follows 5
because both edit `APIClient.swift` and `StoreFile.swift`.

## Cross-plan dependencies

- Needs the schema plan live: `language_packs`, `pack_words`, `pack_word_translations`, `pack_word_body`.
  This plan never alters their columns except `drop column pack_words.sent_at` (and its index).
- Owns `crates/worker/**`, `apps/macos/**`, `web/**`, migrations `202612040000xx_*` and their down scripts in
  `supabase/rollback/`, `supabase/tests` for its
  tables, `docs/prd.md`, `docs/roadmap.md`, new scripts; adds own sections to `docs/architecture.md` and
  `docs/setup-guide.md`. Never touches `crates/cli/**`, `crates/pipeline-worker/**`, `crates/envelope/**`.
- Envelope requests: none. `VocabBody.translations` from the schema plan is sufficient.
<!-- Updated: Red Team 2026-12-02 - parallel worktrees, shared counts, docs ownership -->
- Before every live push, merge `main` so the worktree holds every live migration; `supabase migration list
  --linked` must show no remote-only version. If the pipeline's `20261205*` is live first, rehearse
  `20261203 → 20261205 → 20261204` locally (phase 7).
- `GET /api/admin/packs` uses the schema plan's `pack_counts()`; the setup guide's "migrations and backup"
  section belongs to the schema plan and is linked, not rewritten. The full AC8 UI matrix with real
  translations is the pipeline plan's phase 8.

## Extension points for the pipeline plan

- Admin check: `web::require_admin(&WebUser)` in `crates/worker/src/web.rs` (403 `forbidden`). Every
  `/api/admin/*` route goes through it; add pipeline routes as `/api/admin/pipeline/*` in `lib.rs::route`,
  forwarding over a service binding after the same check.
- Pages: add `web/admin-pipeline.html` + `web/assets/admin-pipeline.js`; reuse `web/assets/session.js`
  (`signedIn()`, `api(path, init)` with Bearer) and the nav in `web/admin.html`.
- Pack import page (follow-up, owner 2026-12-12): `/api/admin/packs*` behind the same check, calling the
  pack import plan's `crates/worker/src/packs.rs` handlers, plus `web/admin-packs.html`. See
  [Follow-ups](#follow-ups).

## Follow-ups

- After this plan is done: the pack import web page, moved here from phase 7 of the
  [pack import plan](../261202-1505-enrichment-pipeline/plan.md) by owner decision on 2026-12-12. Goal, files,
  steps and risks: [followup-pack-import-web-page.md](./followup-pack-import-web-page.md). Not a phase of this
  plan; it starts once this plan and the pack import plan's phases 1 to 6 are done.

## Non-goals

Pipeline jobs, translation providers, CSV, pack editing (pipeline plan); payments and pack purchase; App Store
release; Web Push or cards in the browser; private Realtime channels with RLS; rate limiting beyond Cloudflare.

## Success criteria

- [ ] AC1-AC5 and AC8 pass in phase 8 with evidence in `reports/acceptance.md`.
- [ ] `cargo test --workspace`, `supabase test db`, `swift test`, `xcodebuild` all green.
- [ ] Pre-migration dump exists outside the repo; `CLIENT_TOKEN` secret deleted and its device row revoked.
<!-- Updated: Red Team 2026-12-02 - down scripts -->
- [ ] Down scripts for both migrations rehearsed locally (phase 2, phase 7).
- [ ] PRD, architecture, roadmap and setup guide describe the multi-user system.

## Validation Log

Session 2026-12-02 (owner): `/me` returns Supabase URL and key (phases 3, 5); a real second Google account is
used for AC1/AC2, SQL simulation only as fallback (phase 8); pipeline admin routes are exactly
`/api/admin/pipeline/*` behind `require_admin`. Earlier open questions 1-3 are answered or fixed. No open questions remain.

## Red Team Review

Session 2026-12-02. All accepted findings applied; edits marked `Updated: Red Team 2026-12-02`.

| # | Finding | Severity | Disposition | Applied to |
|---|---|---|---|---|
| 1 | Unique swap breaks old Worker `on_conflict=dedupe_key` | High | Accepted: expand/contract | 2, 7 |
| 2 | `db push` cannot push one version | High | Accepted: post-deploy migration committed in step 7 | 2, 7 |
| 3 | Parallel worktrees miss live migrations | High | Accepted: merge main, gate, order rehearsal | 7, plan |
| 4 | Dump restore as rollback clobbers other plans | High | Accepted: per-migration down scripts | 2, 3, 7 |
| 5 | Exhausted users starve the 50-user tick | High | Accepted: `users.next_check_at` | 2 |
| 6 | Scripts use deleted settings keys and `CLIENT_TOKEN` | High | Accepted: 5 consumers listed, vocab script ported | 7 |
| 7 | `psql -c` with `:'t'`, secrets in argv | High | Accepted: local hash, PG env, SQL on stdin | 7, 8 |
| 8 | getrandom JS backend not in lockfile | High | Accepted: `crypto.getRandomValues` via web-sys | 1, 3 |
| 9 | CPU gate below existing baseline | High | Accepted: gate on `exceededCpu`/outcome | 1 |
| 10 | Owner auto-binding and email fallback | High | Accepted: operator binding, `email_verified` required | 1, 2, 3, 7, 9 |
| 11 | Revoked device keeps the topic | Medium | Accepted: `user_rotate_topic`, ThisDeviceOnly Keychain | 2, 3, 5 |
| 12 | Worker still reads `CLIENT_TOKEN` | Medium | Accepted | 3 |
| 13 | "Đã thuộc" on pre-migration items | Medium | Accepted: backfill, 404 shows error | 2, 6 |
| 14 | Link callback outside the auth session | Medium | Accepted: AppDelegate routing | 5 |
| 15 | Unsafe simulated-user cleanup | Medium | Accepted | 8 |
| 16 | Duplicated counts, docs, AC8 matrix | Medium | Accepted | 3, 7, 8 |
| 17 | Schema contract: stripped translations, `provider` | Medium | Accepted | 6, plan |

<!-- slug: multi-user-web-app -->
