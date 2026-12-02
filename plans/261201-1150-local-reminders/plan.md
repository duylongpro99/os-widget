---
title: "Local reminders"
description: "Let the user create reminders on this Mac, on an active-use interval or at fixed times of day, that What's up shows as a popup and one list/widget row each."
status: done
priority: P2
effort: 16h
branch: main
tags: [feature, macos, frontend]
blockedBy: []
blocks: []
created: 2026-12-01
---

# Local reminders

## Overview

Ticket: [docs/tickets/local-cron.md](../../docs/tickets/local-cron.md). Accepted contract:
[brainstorm report](../reports/brainstorm-261201-1846-local-reminders.md). Today every item comes from the
server; nothing is scheduled on the Mac. This plan adds reminders that live and fire only on this Mac, for
example "look 6 m away" after every 20 minutes of use.

## Outcome

In the Settings window the user creates, edits, enables/disables and deletes reminders. Each has a title,
free text and one schedule: every N minutes of active use, or a time of day on chosen weekdays. When it fires,
the popup shows it and the reminder keeps exactly one row in the list and the widget, moved to the top and
marked unread on each fire.

## Decisions

- **Operator (brainstorm):** two schedule kinds, active-use interval and time of day with weekdays. No cron
  syntax.
- **Operator (brainstorm):** popup as usual plus one list/widget row per reminder, refreshed on each fire.
- **Approach A (brainstorm):** a fired reminder is an `Item` of kind `notification` with id
  `local-reminder-<uuid>` inside `ItemStore`. The store keeps local items through `replaceAll` and applies
  read/delete on them directly, never through the server queue. Definitions live in `reminders.json` next to
  `store.json`.
- **Operator (validation):** two global thresholds, editable on the Settings "Nhắc nhở" tab: the break that
  resets the active-use counter (default 5 minutes; no input, screen locked or Mac asleep) and the catch-up
  window for a time-of-day fire missed while asleep (default 60 minutes, 0 turns catch-up off).
- **Operator (validation):** a time-of-day reminder has one time and a choice of weekdays.
- **Operator (validation):** reminders are managed on a new "Nhắc nhở" tab of the Settings window; the
  connection fields move to a "Kết nối" tab unchanged.
- **Operator (validation):** reminders get their own "Nhắc nhở" entry under "Popup tự mở" in the status menu,
  independent of the `notification` entry (`Item.popupKey`).

## Non-goals

- No sync of reminders between Macs; no server, envelope, CLI or sync-protocol change.
- No cron syntax, Notification Center banners, snooze or sound.
- No firing while the app is not running; no launchd job.
- No iPhone client.

## Phases

| # | Phase | Status | Depends on |
|---|-------|--------|------------|
| 1 | [Reminder model and schedule core](./phase-01-reminder-core.md) | Done | none |
| 2 | [Local reminder items in the store](./phase-02-local-reminder-items.md) | Done | none |
| 3 | [App wiring and Settings UI](./phase-03-app-wiring-and-settings.md) | Done | 1, 2 |
| 4 | [On-device verification and docs](./phase-04-on-device-verification-and-docs.md) | Done | 3 |

Phases 1 and 2 touch disjoint files and can run in parallel. Four phases instead of three because on-device
verification is its own phase in this repo's plans (see the previous plan's phase 7).

## Success Criteria

- [x] AC1: a "Nhìn xa 6 m" reminder on a 20-minute active-use interval shows its popup after 20 minutes of
      continuous use.
- [x] AC2: after a break at least as long as the break threshold (default 5 minutes) the next fire comes
      20 minutes after the user returns; changing the threshold in Settings takes effect.
- [x] AC3: each reminder has one row in the list and widget; every fire moves it to the top as unread.
- [x] AC4: a time-of-day reminder fires at its time on its weekdays; one missed while asleep is caught up
      once on wake when within the catch-up window (default 60 minutes; 0 means none).
      Shown on the device except the catch-up fire within the window, which the unit tests cover
      (`ReminderSchedulerTests.swift:187`, `:224`); accepted by the operator on 2026-12-02.
- [x] AC5: quiet mode suppresses the popup but the row is still refreshed; the "Nhắc nhở" popup toggle
      silences only reminders and the `notification` toggle no longer silences them.
- [x] AC6: read and delete on a local row work from the list and the widget with no request to the Worker;
      a full sync keeps local rows. Deleting the row hides it until the next fire.
- [x] AC7: reminders survive an app restart; edits in Settings take effect without a restart.
- [x] AC8: `swift test` covers the active-use counter, the time-of-day next fire and local items surviving
      `replaceAll` without entering the queue.

## Risks

- Idle detection in App Sandbox (`CGEventSource.secondsSinceLastEventType`): verified on 2026-12-02. It works
  inside App Sandbox with no prompt when called with the any-input event type `CGEventType(rawValue: ~0)`
  (wrapped as `ActiveUseClock.systemIdleSeconds()`); `.null` is 0, not the any-input type, and does not track
  input.
- A 20-minute reminder adds about 30–40 widget reloads a day on top of today's budget.


## Validation Log

### Session 1 — 2026-12-01

#### Verification Results
- **Tier:** Standard (4 phases)
- **Claims checked:** 14
- **Verified:** 13 | **Failed:** 0 | **Unverified:** 1
- Verified: `ItemStore.replaceAll` drops non-server items (`ItemStore.swift:139`); `enqueue` is the only
  path into `queue` (`ItemStore.swift:159-243`); engine sends `store.queue` (`SyncEngine.swift:254`) and calls
  `replaceAll` (`SyncEngine.swift:328`); popup observes `announcement` (`PopupController.swift:62`);
  `PopupPolicy.suppressReason` uses `item.kind` (`PopupPolicy.swift:81-85`); status menu lists kinds from
  `store.items` (`StatusMenu.swift:55`); `project.yml` app target `sources: [App]` (line 25); setup guide
  describes Settings fields (`docs/setup-guide.md:60`); `ThemeClock` observes `NSWorkspace` wake
  (`ThemeClock.swift:37`); `TempStoreDirectory`, `TestClock`, `StoreReader.read` exist; file-local `Logger`
  pattern (`Pronunciation.swift:49`); `AppDelegate` start-up order (`AppDelegate.swift:24-45`).
- Unverified: `CGEventSource` idle time inside App Sandbox; settled by the phase 1 spike on the device.

#### Questions
1. **[Scope]** Should the break threshold (5 min) and the catch-up window (1 h) be editable?
   - Options: Fixed values | Editable in Settings | Editable per reminder
   - **Answer:** Editable in Settings
   - **Rationale:** adds `ReminderSettings` and two fields; changes the clock and schedule APIs.
2. **[Scope]** How many times of day can one fixed-time reminder have?
   - Options: One time per reminder | Several times per reminder
   - **Answer:** Other
   - **Custom input:** "có thể chọn ngày nhắc"
   - **Rationale:** read as "keep the weekday choice"; the plan keeps one time plus weekdays. Listed as an
     open question in case specific calendar dates were meant.
3. **[Architecture]** Where are reminders managed?
   - Options: Tab in Settings window | Separate "Nhắc nhở…" window
   - **Answer:** Tab in Settings window
4. **[Behaviour]** Should reminders share the `notification` popup toggle?
   - Options: Separate reminder toggle | Share 'notification' toggle
   - **Answer:** Separate reminder toggle

#### Confirmed Decisions
- Thresholds: global, editable in Settings, defaults 5 min and 60 min.
- Daily schedule: one time plus weekdays per reminder.
- UI: Settings window gets "Kết nối" and "Nhắc nhở" tabs.
- Popup: `Item.popupKey` gives local rows their own "reminder" toggle.

#### Impact on Phases
- Phase 1: `ReminderSettings` in `reminders.json`; clock and catch-up take thresholds from it; logger is
  file-local so phases 1 and 2 stay file-disjoint.
- Phase 2: `Item.popupKey`; `PopupPolicy` checks it; tests for both toggles.
- Phase 3: threshold fields on the tab; `StatusMenu.kinds(in:)` uses `popupKey`.
- Phase 4: checks for the toggles and thresholds; docs mention them.

### Whole-Plan Consistency Sweep
- Files reread: plan.md, phase-01-reminder-core.md, phase-02-local-reminder-items.md,
  phase-03-app-wiring-and-settings.md, phase-04-on-device-verification-and-docs.md
- Decision deltas checked: 5 (editable thresholds, daily form, tabs, popup key, logger ownership)
- Reconciled stale references: 4 (fixed 300 s and 3600 s in phase 1, `Log.reminder` in phase 1, the shared-toggle risk in plan.md)
- Unresolved contradictions: 0

<!-- slug: local-reminders -->
