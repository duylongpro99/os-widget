# Brief: local-reminders-p03-cook

You are session "local-reminders-p03-cook". Your only job: with /ak-cook, implement phase 3 (app wiring and Settings UI) of the Local reminders plan on your own branch and worktree. You do NOT merge to main. The supervisor is session "local-reminders-supervisor". A later session, "local-reminders-p03-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1150-local-reminders/plan.md (Decisions, Non-goals, Success Criteria, Validation Log) and /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/phase-03-app-wiring-and-settings.md (untracked: it exists only in the main checkout, not in your worktree, so read it by this absolute path), the two review reports plans/reports/code-review-261202-reminder-schedule-core.md and plans/reports/code-review-261202-local-reminder-items.md, the sources under `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/`, the store additions in `Store/ItemStore.swift` (`fireReminder`, `updateReminderItem`, `removeReminderItem`) and `Model/Item.swift` (`isLocal`, `popupKey`, `reminderPopupKey`), then the app files the phase names (`App/AppDelegate.swift`, `App/AppEnvironment.swift`, `App/ThemeClock.swift`, `App/Popup/PopupController.swift`, `App/Settings/SettingsWindow.swift`, `App/MenuBar/StatusMenu.swift`).
- State: main is at 3511b8e with phases 1 and 2 merged. `cd apps/macos/OSWidgetKit && swift test` passes 438 tests in 42 suites.
- Operator decisions, all in the plan: reminders are managed on a new "Nhắc nhở" tab of the Settings window and the connection fields move to a "Kết nối" tab unchanged; the two thresholds are editable on that tab; reminders have their own "Nhắc nhở" entry under "Popup tự mở"; a time-of-day reminder is one time plus weekdays ("Thứ trong tuần (Đề xuất)", 2026-12-02 09:30).
- Facts from phase 1 that correct or extend the phase text:
  - Idle time comes from `ActiveUseClock.systemIdleSeconds()`. Never call `CGEventSource` with `.null`; that value does not follow user input.
  - On lock, display sleep and system sleep call `clock.pause(at: now, idleSeconds: ActiveUseClock.systemIdleSeconds())`, so idle before the lock counts toward the break; on unlock and wake call `resume(at:)`.
  - On every tick call `tick(at:idleSeconds:)` then `due(at:)` with the same `now`. When `ReminderStore` changes call `setReminders(_:)` and `apply(_:)` for settings.
  - A timer that fires late (App Nap) or a system clock that jumps forward is counted as use by the clock. Keep the 30-second timer regular (tolerance 5 as the phase says, and prevent App Nap from stretching it if it does), and on `NSSystemClockDidChange` handle the active-use clock as well as the daily timers.
  - The runner keeps its own `lastCheck` for `DailySchedule.missedFire`; a missed fire is caught up once.
  - `ReminderStore.add` and `update` throw `ReminderValidationError`, whose `.message` is the Vietnamese text for the form.
- No other session is working on code now.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. feat/reminder-runner-and-settings; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-reminder-runner-and-settings).
2. Do the phase's steps in order. Keep decision logic that can be pure (which reminders fire on a tick, the daily reschedule and catch-up choice, the schedule summary text such as "Mỗi 20 phút dùng máy" and "14:00 · T2–T6") in small types you can test; you may add such helpers with tests under `OSWidgetKit/Sources/OSWidgetKit/Reminders/` and its tests, and say so in your report. Timers, notifications and views stay in `App/`.
3. The connection tab must look and behave exactly as the Settings form does today.
4. Do not launch the app. A build run from a scratch folder would share the real App Group store with the installed app and would re-register its Login Items entry to the scratch path. The launched smoke check in the phase's Verification (a 1-minute reminder firing) moves to phase 4, which installs the build properly. Instead, verify without launching: unit tests for the pure logic, and offscreen renders of `RemindersSettingsView` (list with two reminders, the add/edit sheet for each schedule kind with a validation message, the threshold fields) and of the connection tab, in light and dark, with a scratch harness outside the repo; look at the images yourself and put their findings in your report.
5. Write your report to plans/reports/cook-261202-reminder-runner-and-settings.md on your branch and commit it.
6. Out of scope: phase 4 (install, on-device checks, docs/architecture.md, docs/setup-guide.md); the sync engine and the Worker; the phase status in plan.md or the phase file (the review sets it); anything in the plan's Non-goals (no sound, snooze, Notification Center banner, launchd job).

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes with at least 438 tests (more when you add helpers).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds, and the same with `-configuration Release`; no new warnings from files you changed; delete the derived data after, and remove any LaunchServices or pluginkit registration your build added, as docs/setup-guide.md says.
- `git grep -n "eventType: .null" -- apps/macos` is empty.
- Logs carry no reminder title or text (`reminder.fired kind=interval|daily id=…` only).
- Commit messages, code comments, test names and the branch name contain no plan, phase or decision IDs.
- A flaky test: rerun it alone, record its name and report it; do not edit the test to pass.

Rules
- Write scope: your branch and worktree, only `apps/macos/App/Reminders/`, `apps/macos/App/Settings/`, `apps/macos/App/AppEnvironment.swift`, `apps/macos/App/AppDelegate.swift`, `apps/macos/App/MenuBar/StatusMenu.swift`, pure helpers and tests under `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/` and `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/`, and your report; scratch files outside the repo. If a compile error forces a small change elsewhere, make it and report it. Do not touch main, the plan folder, the Keychain token, the App Group data (`store.json`; do not create a real `reminders.json`), the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app, including the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. If a signing or Keychain dialog blocks xcodebuild, do not try to answer it: tell the supervisor what the dialog says and go on with what does not need the build.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, what changed per file (paths from the repo root with file:line for the timer, the pause and resume observers, the daily reschedule and catch-up, the store observation, the tab view, the status menu change), helpers added to OSWidgetKit and their tests, test count, both xcodebuild results, what the offscreen renders showed, what phase 4 must check on the device because you could not, the report path, and any deviation from the phase with its reason. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
