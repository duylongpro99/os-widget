---
phase: 4
title: "On-device verification and docs"
status: done
priority: P2
effort: "3h"
dependencies: [3]
---

# Phase 4: On-device verification and docs

## Goal

Prove AC1–AC8 on the installed `What's up.app` and record reminders in the docs.

## Files to Create / Modify

- Create: `plans/261201-1150-local-reminders/reports/acceptance.md`
- Modify: `docs/architecture.md` (§6: new subsection "Nhắc nhở cục bộ"; §1 note that some items are local)
- Modify: `docs/setup-guide.md` §"Cài đặt…" (line 60 lists the four connection fields): say they are now on
  the "Kết nối" tab and add a short "Nhắc nhở" tab description.

## Tasks & Steps

- [x] Install the Release build to `/Applications/What's up.app` as in the setup guide.
- [x] AC1/AC3: create a 2-minute interval reminder (stand-in for 20 minutes), use the Mac, check popup,
   one list row, one widget row; let it fire twice and confirm still one row, unread, on top.
- [x] AC2: lock the screen 5 minutes, unlock, confirm the next fire is 2 minutes after unlock; then idle
   without locking 5 minutes (only if the idle API works, per phase 1).
- [x] AC4: daily reminder 2 minutes ahead on today's weekday fires; sleep the Mac across its time and wake
   within the hour, confirm one catch-up. (Done except the catch-up fire within the window: the Mac woke
   after both times had left the window; covered by the unit tests and accepted by the operator on 2026-12-02.)
- [x] AC5: quiet mode on, fire, no popup, row refreshed. Then quiet mode off: turn off "Nhắc nhở" in
   "Popup tự mở", fire, no popup; turn off `notification` only, fire, popup shows.
- [x] Thresholds: set the break to 2 minutes, lock 2 minutes, confirm the counter reset; set catch-up to 0,
   sleep across a daily time, confirm no catch-up.
- [x] AC6: read and delete from list and widget; `log stream --predicate 'subsystem == "local.oswidget.app"
   AND category == "sync"'` shows no PATCH/DELETE for the local id; press "Thử lại ngay"/wait for a full
   sync and confirm the row stays.
- [x] AC7: quit and relaunch, reminders and rows remain; edit a reminder's text and see the row change.
- [x] AC8: `swift test` output attached.
- [x] Update `docs/architecture.md` §6 with: where definitions live (`reminders.json`), local ids, store
   rules (kept through full sync, no queue), active-use rule and the two editable thresholds with defaults, catch-up rule, the `reminder` popup
   toggle, log lines.

## Verification

- `reports/acceptance.md` lists each AC with the observation and date.
- Docs claims match source (file names, thresholds, log category).
