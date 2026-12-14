---
title: "Pack marketplace web app"
description: "Accounts tied to a Mac (gmail username, sign-in code shown in the app), a same-origin web marketplace of language packs that users add to their library, per-user sending and known words, and translations on the Mac."
status: completed
priority: P1
effort: 62h
branch: main
tags: [feature, backend, database, frontend, macos, auth]
blockedBy: []
blocks: []
created: 2026-12-02
revised: 2026-12-13
---

# Pack marketplace web app

## Overview

Revised 2026-12-13 by owner decision. The first version (Clerk sign-in, web device linking, translation choice
on the web, live acceptance, Clerk production) is in git history of this folder. The brainstorm
([brainstorm](../reports/brainstorm-261202-1525-multi-user-language-packs.md)) still gives the product
direction; this file overrides it where they differ. Both plans this one depended on are completed:
[language-pack-schema](../261202-1450-language-pack-schema/plan.md) and
[pack import](../261202-1505-enrichment-pipeline/plan.md) (owner-written, pre-translated packs imported from
Excel or JSON; no enrichment, no machine translation, `provider` is always null).

## Outcome

The web app is a **marketplace of language packs**, not a second place to read cards. A user browses the
published packs, opens a pack page, adds a pack to their library, turns owned packs on or off, sets how often
cards are sent, and manages known words. Cards still appear only on the Mac. Each user receives only their own
items and Realtime signals, at their own interval, never the same word twice in a local day and never a known
word. The owner sees an admin page; anyone else gets 403.

## Must

Every web page follows the approved design kit: [docs/web-design-system.md](../../docs/web-design-system.md),
[tokens.css](../../docs/design/web/tokens.css) and [prototype.html](../../docs/design/web/prototype.html).
Screens the kit does not have yet (sign-in by code, store, pack page, library) are designed in the kit first
(phase 1) and approved by the owner before phase 4 builds them.

## Decisions (owner, 2026-12-13)

- **No Clerk.** An account is created from the Mac app: the user types a gmail address (format check only, no
  email verification). The app registers the Mac as a device of that account and keeps a device token in the
  Keychain.
- **Web sign-in = email + 6-digit code shown in the Mac app.** The app asks the Worker for a code (one-time,
  5 minutes, 5 wrong tries end it). The web exchanges email + code for an HttpOnly session cookie. A person
  without a linked Mac cannot sign in.
- A second Mac joins an existing email only with a code from an already linked Mac (same code mechanism), so
  typing someone else's email never takes over their account.
- **Marketplace without payment.** Packs carry `price_vnd` (0 = "Miễn phí") and a description. "Lấy gói" adds
  a free pack to the library at once. A priced pack shows its price and "Sắp mở bán", disabled. Ownership
  (`user_packs`) is the hook a later payment plan uses. New users own nothing; the owner keeps every current
  pack.
- **Web keeps:** store, pack page, library (owned packs on/off), sending on/off and interval, recent words and
  known words. **Web drops:** device list and link page, translation language, card display or history.
- **Mac keeps:** translated cards and "Đã thuộc" (phase 6). The translation language is chosen in the app's
  Settings ("Theo máy" or a language), stored locally; the server sends every translation in the body.
- **Admin** = the owner row, bound by an operator SQL step (`owner_bind(email)`). The admin page lists users
  and packs and edits a pack's description and price.
- **No test writing and no live checks in this plan.** The owner tests and accepts. Each phase only has to
  build (`cargo build` for wasm, `worker-build`, `xcodebuild build`, migration applies on `supabase db
  reset`). Existing test suites that the change breaks are listed in the phase report, not fixed.
- Kept from the first version: per-user `vocab_tick` with `next_check_at`, expand/contract migration with down
  scripts, empty-payload broadcast to a secret per-user topic, `/me` returns the Supabase URL and key so
  Settings asks only for the Worker URL.
- Added 2026-12-13 after the design review (owner): a user's timezone follows their own device. The Mac sends
  its timezone with device `PATCH /me` when `GET /me` reports another one (the web library still PATCHes the
  browser's). A 401 on a device call deletes the device token from the Keychain as well as the stored account.
  "Huỷ liên kết" needs no confirmation. The web drops the card preview and the inline confirm.
- Added 2026-12-13 after code review (owner): unlinking a Mac also ends every web session of its account. A
  Mac linked with a leaked code is removed by the operator (`delete from devices where ...`), documented in
  phase 7.
- Dropped from the first version: topic rotation on unlink (the broadcast payload is empty, so a stale topic
  leaks only "something changed"); `settings` broadcast; `translation_lang` on the server; Clerk vars.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [Marketplace screens in the design kit](./phase-01-marketplace-design.md) | Done | — |
| 2 | [Per-user schema](./phase-02-per-user-schema.md) | Done | — |
| 3 | [Worker accounts, sessions and API](./phase-03-worker-auth-and-api.md) | Done | 2 |
| 4 | [Web marketplace](./phase-04-web-app.md) | Done | 1, 3 |
| 5 | [macOS account and per-user signal](./phase-05-macos-account.md) | Done | 3 |
| 6 | [macOS translations and known words](./phase-06-macos-translations-and-known.md) | Done | 5 |
| 7 | [Deploy and docs](./phase-07-deploy-and-docs.md) | Done | 4, 6 |

Phases 1 and 2 can start together. Phase 4 (`web/`) and phase 5 (`apps/macos/`) touch disjoint files and can
run in parallel. Phase 6 follows 5 because both edit `APIClient.swift`, `SyncEngine.swift` and Settings.

## Ownership

Owns `crates/worker/**` (except the handlers in `packs.rs`, which it calls), `apps/macos/**`, `web/**`,
migrations `20261214*` and their down scripts in `supabase/rollback/`, `docs/prd.md`, `docs/roadmap.md`, new
scripts; adds own sections to `docs/architecture.md` and `docs/setup-guide.md`; extends the design kit in
`docs/design/web/` and `docs/web-design-system.md`. Never touches `crates/cli/**` or `crates/envelope/**`.

## Follow-ups

- The pack import web page ([followup-pack-import-web-page.md](./followup-pack-import-web-page.md)) starts after
  this plan; it plugs into `require_admin` and the admin nav made here.

## Non-goals

Payments and checkout; email verification; password sign-in; Web Push or cards in the browser; device
management on the web; private Realtime channels with RLS; rate limiting beyond the code attempt limit and
Cloudflare; writing tests; live acceptance.

## Success criteria

- [x] The phase 1 screens are approved by the owner and every built page matches the kit.
- [x] Builds pass: wasm `cargo build`, `worker-build --release`, `xcodebuild build`, `supabase db reset`.
- [x] Deployed: migration live (dump skipped by owner decision 2026-12-14), Worker and web live, owner bound, owner's Mac keeps
      working with its old token as an owner device, `CLIENT_TOKEN` secret deleted.
- [x] PRD, architecture, roadmap and setup guide describe accounts, the marketplace and per-user sending.

<!-- slug: multi-user-web-app -->
