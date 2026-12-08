---
phase: 8
title: "Live acceptance"
status: pending
priority: P1
effort: "5h"
dependencies: [7]
---

# Phase 8: Live acceptance

## Goal

Show acceptance criteria 1-5 and 8 on the live system with a second user, and record evidence.

## Context

- <!-- Updated: Red Team 2026-12-02 - real second Google account; safe SQL -->
  Second user (owner decision): the owner's **second Google account**, signed in through Clerk, is user B for
  AC1 and AC2 (web UI and a linked Mac). Fallback only if that sign-in is impossible: create user B with
  `select web_user('sim-user-b', '<email>')` and a token from `scripts/new-device-token.sh sim-user-b
  "Simulated Mac"`; all SQL goes through the `PG*` env split with SQL on stdin
  (`scripts/acceptance-vocab.sh:83-99`), never `psql -c` with secrets in argv.
- Broadcast evidence: `realtime.messages` keeps sent broadcasts with their `topic` (checked in phase 2 tests).
- Scripts must never print tokens (pattern of `scripts/measure-worker.sh:21-32`: headers from 0600 files).

## Files

- Create: `scripts/acceptance-multi-user.sh` (needs `PUBLISH_TOKEN`, `TOKEN_A` (owner device), `TOKEN_B`
  (second user device), `SUPABASE_DB_URL`; subcommands per criterion)
- Create: `plans/261202-1503-multi-user-web-app/reports/acceptance.md`

## Checks

| AC | How | Pass when |
|---|---|---|
| 1 | Open `/` signed out: only the Google button. Owner opens `admin.html`: tables shown. User B (second Google account) opens `admin.html` and calls `GET /api/admin/users` with its session token. Fallback only: the `ADMIN_EMAIL` swap. | Only Google offered; owner sees admin; B gets "Không có quyền" and 403 `forbidden`. |
| 2 | User B (second Google account) links a second Mac (or a second macOS user account on the same Mac) from Settings → web confirm (no token typed); `TOKEN_B` for the script comes from `new-device-token.sh <B's clerk id>`. Script: publish as owner; `GET /items` and `GET /events` with `TOKEN_B` do not contain it; a vocab tick for B creates an item absent for A; `realtime.messages` rows since t0 have only the topic of the item's owner; `PATCH /items/<A's id>` with `TOKEN_B` → 404. | All hold; the second Mac (if real) shows only its own cards. |
| 3 | `select count(*)` of the English pack and rows with `context` equal the schema plan's counts; on the web the user turns English off → next due tick for that user is `exhausted_today`; on again → sent; changes interval to 5 → cards 300 ± 60 s apart. | Counts equal; toggles and interval take effect. |
| 4 | User B (real, or simulated fallback): interval 5, timezone `Asia/Saigon`, for 24 h. Then SQL: per user and local day, `count(*) = count(distinct vocab_word)` on `items where source = 'vocab-cron'`; tick logs show `exhausted_today` after the pack is used up. | No duplicates per local day for any user; `exhausted_today` logged; no item created on those ticks. |
| 5 | Before the 24 h run, mark word W known for user B (`POST /api/known` or SQL through `user_mark_known`) and click "Đã thuộc" on a popup card for A. After the run, B is `exhausted_today`; unmark W on the web (or `DELETE /api/known/...`). Attach `supabase test db` output for the SQL tests of both paths. | W and A's word never appear in the 24 h items; the next due tick after unmarking sends exactly W to B (W was not sent that local day, so it is the only candidate). |
| 8 | <!-- Updated: Red Team 2026-12-02 - AC8 scope --> Unit level: `swift test --filter VocabDisplayTests` output attached. One smoke card: a vocab item with a `vi` translation (phase 6 smoke path) for the owner; switch "Tiếng Việt" → "Theo máy" (macOS primary English) → missing language in the popup. | Popup re-renders each time without a new item. The full UI matrix (list, detail, widget) with real pack translations is the pipeline plan's phase 8. |

## Tasks & Steps

1. [ ] Write `acceptance-multi-user.sh` with subcommands `isolation`, `packs`, `day <user>`, `known`.
2. [ ] Run AC1, AC2, AC3, AC8 in one session; start the 24 h run for AC4/AC5 (user B on 5 minutes).
3. [ ] After 24 h: `day` and `known` checks; record tick CPU from `wrangler tail` (p50, max) with N users.
4. [ ] Restore any temporary setting (intervals, `ADMIN_EMAIL`). If a simulated user was created, delete it
   in one transaction: `delete from users where clerk_user_id = 'sim-user-b' and not is_owner returning id`,
   commit only when exactly 1 row is returned (else roll back and investigate); cascades devices, items,
   state. The real user B stays unless the owner asks to remove it. <!-- Updated: Red Team 2026-12-02 - safe cleanup -->
5. [ ] Update `docs/roadmap.md` results and PRD status line; mark plan phases done via `ak plan`.

## Verification

- `reports/acceptance.md` with each criterion, command output (tokens redacted), screenshots for UI checks.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| 288 ticks × users push cron CPU over 10 ms | `exceededCpu` on scheduled events | Move `vocab_tick` to `pg_cron` as architecture §4.4 already plans; no Worker change. |
| Mac asleep during the 24 h run | gaps | Criteria are server-side SQL checks; the Mac only shows cards. |
| Second Google account sign-in fails | cannot show real second-user web UI | Fallback: simulated user for AC2/AC4, `ADMIN_EMAIL` swap for AC1; record why in the report. |

## Rollback

Read-only apart from the simulated user and temporary settings, which task 4 restores.
