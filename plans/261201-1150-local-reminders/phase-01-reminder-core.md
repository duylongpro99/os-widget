---
phase: 1
title: "Reminder model and schedule core"
status: done
priority: P2
effort: "4h"
dependencies: []
---

# Phase 1: Reminder model and schedule core

## Goal

Pure, tested types in `OSWidgetKit` that define a reminder, persist the definitions, count active use and
compute when a time-of-day reminder fires next. No AppKit, no timers.

## Context

- Store files live in the `StoreLocation` directory (`OSWidgetKit/Config/StoreLocation.swift`); `store.json`
  is written only by the app (`ItemStore`). `reminders.json` follows the same rule.
- Tests use `TempStoreDirectory` and `TestClock` (`Tests/OSWidgetKitTests/StoreTestSupport.swift`).
- Logs: declare a file-local `Logger(subsystem: "local.oswidget.app", category: "reminder")` in
  `ReminderStore.swift`, as `Cards/Pronunciation.swift:49` does, so phase 1 does not touch `Model/Item.swift`
  (owned by phase 2).

## Files to Create / Modify

- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/Reminder.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderStore.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift`
- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/DailySchedule.swift`
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/ReminderCoreTests.swift`

## Design

- `Reminder: Codable, Identifiable, Hashable`: `id: UUID`, `title` (non-empty, one line), `text` (markdown,
  may be empty), `enabled: Bool`, `schedule: Schedule`.
- `Schedule`: `.activeUse(minutes: Int)` (1...480) or `.daily(hour: Int, minute: Int, weekdays: Set<Int>)`
  (weekdays use `Calendar` numbering 1–7, non-empty). Encoded with a `type` key so new cases can be added.
<!-- Updated: Validation Session 1 - thresholds editable in Settings -->
- `ReminderSettings: Codable, Hashable`: `breakMinutes` (1...60, default 5) and `catchUpMinutes` (0...240,
  default 60; 0 means no catch-up). Global for all reminders.
- `ReminderStore` (`@MainActor @Observable`): loads/saves `reminders.json` (`{"version": 1, "settings": {...},
  "reminders": [...]}`) in the `StoreLocation` directory, `add`, `update`, `remove`, `setEnabled`,
  `setSettings`; a missing `settings` key decodes to the defaults; lossy decoding like `StoreFile` so one bad entry is dropped, not
  the file. `nil` location means in memory (tests).
- `ActiveUseClock` (value type, fed by the app): `tick(at:idleSeconds:)` and `pause(at:idleSeconds:)`/`resume(at:)` for
  lock and sleep (a break runs from the last input before the pause). It accumulates elapsed time while active; an idle stretch or a pause of at least
  `breakThreshold` (from `ReminderSettings.breakMinutes`, settable while running) resets the accumulated time of every interval reminder to zero. Idle shorter than
  the threshold still counts as use. Per reminder it keeps the seconds of use since its last fire or reset;
  `due(at:) -> [Reminder.ID]` returns interval reminders that reached their minutes and restarts their count.
  A newly enabled or edited reminder starts at zero.
- `DailySchedule.nextFire(after:schedule:calendar:)` returns the next matching date (handles DST through
  `Calendar.nextDate`). `DailySchedule.missedFire(lastCheck:now:schedule:graceSeconds:)` returns the most
  recent matching date in `(lastCheck, now]` only when `now - date <= graceSeconds` (from `ReminderSettings.catchUpMinutes`).

## Tasks & Steps

- [x] Spike first (30 min max): in a sandboxed build of the app, log
   `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)` (the
   `kCGAnyInputEventType` value; `.null` is 0 and is not it) and confirm it grows while idle and resets on
   input, with no permission prompt. Record the result in this file. If it fails, the clock is fed only by
   lock/sleep pause/resume and "sitting still without locking" is not detected; note this in plan.md Risks
   and continue.
   - Result (2026-12-02): works. In a minimal ad-hoc signed app with `com.apple.security.app-sandbox`
     (sandbox confirmed active), 60 one-second samples ranged 0.62–29.62 s, grew steadily while idle and
     dropped back to about 0.6 s on input; no permission prompt. `.hidSystemState` matched each sample.
     With `.null` the call returned a large, steadily growing value (about 419 857 s) unrelated to input.
     The call is wrapped as `ActiveUseClock.systemIdleSeconds()`.
- [x] Write `Reminder` and `Schedule` with validation (`Reminder.validated(...)` returns an error message
   for an empty title, a title with a newline, minutes out of range, empty weekdays).
- [x] Write `ReminderStore` with load/save and lossy decoding.
- [x] Write `ActiveUseClock`.
- [x] Write `DailySchedule`.
- [x] Tests: interval fires at exactly N minutes of ticks; idle 4 min still counts; idle 5 min resets;
   pause/resume over 5 min resets; two reminders with different intervals keep separate counts; editing
   resets; next fire across weekday gaps and a DST change in `Asia/Saigon` and `Europe/Berlin`; missed fire
   within the grace returned, one minute past it not, grace 0 never; a changed break threshold applies
   to the next idle stretch; `reminders.json` round-trip, missing `settings` gives defaults, one corrupt
   entry dropped.

## Verification

- `cd apps/macos/OSWidgetKit && swift test --filter ReminderCoreTests`
- `swift test` (whole package) stays green.

## Risk Assessment

- Idle API blocked by the sandbox: signal is the spike in step 1 returning 0 or a constant. Response: adjust
  within the plan (lock/sleep only), do not add an Accessibility entitlement.
