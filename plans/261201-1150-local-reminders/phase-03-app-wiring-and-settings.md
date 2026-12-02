---
phase: 3
title: "App wiring and Settings UI"
status: done
priority: P2
effort: "6h"
dependencies: [1, 2]
---

# Phase 3: App wiring and Settings UI

## Goal

The running app fires reminders on schedule through the store from phase 2, and the Settings window lets
the user manage them.

## Context (verified)

- Start-up wiring: `App/AppDelegate.swift:24-45` builds `AppEnvironment.live()` then starts `themeClock`,
  `SyncWiring`, `WidgetWiring`, `MenuBarController`, `PopupController`.
- `AppEnvironment` (`App/AppEnvironment.swift`) holds `config`, `tokenStore`, `store`, `themeClock`.
- `ThemeClock` (`App/ThemeClock.swift`) already reacts to wake, clock and time-zone changes; reuse its
  notification pattern.
- Settings: `App/Settings/SettingsWindow.swift`, one SwiftUI `Form` with connection fields, fixed width 460.
- Popup decisions go through `PopupPolicy` (quiet mode, per-kind setting, list open), so AC5 needs no new
  popup code. Widget reloads follow store changes through `WidgetReloader`.

## Files to Create / Modify

- Create: `apps/macos/App/Reminders/ReminderRunner.swift`
- Create: `apps/macos/App/Settings/RemindersSettingsView.swift`
- Modify: `apps/macos/App/AppEnvironment.swift` (add `reminders: ReminderStore`)
- Modify: `apps/macos/App/AppDelegate.swift` (start the runner)
- Modify: `apps/macos/App/Settings/SettingsWindow.swift` (tabs "Kết nối" and "Nhắc nhở")
- Modify: `apps/macos/App/MenuBar/StatusMenu.swift` (popup toggles list `popupKey`, label "Nhắc nhở")
- No `project.yml` change: the app target uses `sources: [App]` (`apps/macos/project.yml:25`), which
  includes new subfolders.

## Design

- `ReminderRunner` (`@MainActor`): a 30-second repeating timer calls `clock.tick(at:idleSeconds:)` with the
  idle API from phase 1, then fires `due` interval reminders. Pauses the clock on
  `NSWorkspace.willSleepNotification`, `screensDidSleepNotification` and the distributed
  `com.apple.screenIsLocked`; resumes on `didWake`, `screensDidWake`, `com.apple.screenIsUnlocked`.
- Time-of-day: one `Timer` per enabled daily reminder at `DailySchedule.nextFire`; rescheduled after each
  fire, on wake (`missedFire` for catch-up), on `NSSystemClockDidChange` and time-zone change.
- Fire = `store.fireReminder(id:title:text:)`; log `reminder.fired kind=interval|daily id=…` (no title or
  text in logs).
- The runner observes `ReminderStore` (`withObservationTracking`, as `PopupController` does) so add, edit,
  enable/disable and delete apply at once: edit calls `store.updateReminderItem`, delete calls
  `store.removeReminderItem`, and both reset the reminder's schedule state.
- Settings "Nhắc nhở" tab: list of reminders with an enable toggle, title and a schedule summary ("Mỗi 20
  phút dùng máy", "14:00 · T2–T6"); add/edit sheet with title, text (multi-line), schedule kind picker,
  minutes stepper or time picker plus weekday toggles; delete with the row's button. Validation messages
  come from `Reminder.validated`.
<!-- Updated: Validation Session 1 - thresholds editable, own popup toggle -->
- The same tab has two global fields below the list: "Nghỉ bao lâu thì tính lại từ đầu" (minutes, 1–60)
  and "Nhắc bù khi máy thức nếu trễ không quá" (minutes, 0–240, 0 = không nhắc bù), saved to
  `ReminderSettings`; the runner applies a change on the next tick.
- Status menu "Popup tự mở": `StatusMenu.kinds(in:)` (`App/MenuBar/StatusMenu.swift:55`) collects
  `popupKey` instead of `kind`; the `reminder` entry is titled "Nhắc nhở", others keep their kind name.

## Tasks & Steps

- [x] Add `ReminderStore` to `AppEnvironment` (`StoreLocation.appGroup()`, in-memory fallback like
   `ItemStore.live()`).
- [x] Write `ReminderRunner` with the interval path; start it from `AppDelegate`.
- [x] Add the daily path with catch-up and clock-change rescheduling.
- [x] Add observation of `ReminderStore` for live edits.
- [x] Split Settings into two tabs and write `RemindersSettingsView` with the add/edit sheet and the two
   threshold fields.
- [x] Switch the status menu's popup toggles to `popupKey`.
- [x] Build: `xcodegen` then `xcodebuild` Release as in [setup-guide.md](../../docs/setup-guide.md); fix
   warnings introduced by this phase.

## Verification

- `cd apps/macos/OSWidgetKit && swift test`
- Release build succeeds; app launches; a 1-minute interval reminder fires within ~90 s of use and shows a
  popup and one list row (quick smoke, full checks in phase 4).
- Done 2026-12-02: `swift test` passes 464 tests in 43 suites and the Release build succeeds. The launched
  smoke check (app launches, 1-minute reminder fires) was not run here and moved to phase 4, which runs it
  on the device with its full checks.

## Risk Assessment

- A 30 s tick adds wake-ups: negligible CPU, but the timer uses `tolerance = 5` to let macOS coalesce it.
- Settings window grows from one form to tabs; keep the connection tab identical to today.
