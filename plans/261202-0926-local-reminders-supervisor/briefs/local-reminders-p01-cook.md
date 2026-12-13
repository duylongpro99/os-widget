# Brief: local-reminders-p01-cook

You are session "local-reminders-p01-cook". Your only job: with /ak-cook, implement phase 1 (reminder model and schedule core) of the Local reminders plan on your own branch and worktree. You do NOT merge to main. The supervisor is session "local-reminders-supervisor". A later session, "local-reminders-p01-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully, from the main checkout by absolute path (the plan folder is untracked, so your worktree will not contain it): /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/plan.md (Decisions, Non-goals, Success Criteria, Validation Log) and /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/phase-01-reminder-core.md, then the files the phase names (`Config/StoreLocation.swift`, `Store/ItemStore.swift` and `StoreFile` for the lossy-decoding pattern, `Tests/OSWidgetKitTests/StoreTestSupport.swift`, `Cards/Pronunciation.swift:49` for the file-local Logger).
- Main is at 67f7e31. `cd apps/macos/OSWidgetKit && swift test` passes 377 tests in 36 suites.
- Operator decision (2026-12-02 09:30, verbatim): "Thứ trong tuần (Đề xuất)" to the question whether "có thể chọn ngày nhắc" means weekdays. So a time-of-day reminder is one time plus a set of weekdays, exactly as the phase says. No calendar dates.
- Running in parallel: "local-reminders-p02-cook" on its own branch edits `Store/ItemStore.swift`, `Model/Item.swift`, `Popup/PopupPolicy.swift` and adds `LocalReminderItemTests.swift`. Do not touch those files. Your files are all new, so there is no merge conflict.
- Phase 3 (app wiring and Settings UI) builds on your public API. Keep the names and signatures the phase gives; where you must choose, choose what a 30-second timer in the app and a SwiftUI form can call directly, and list every public type and method in your report.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. feat/reminder-schedule-core; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-reminder-schedule-core).
2. Spike first, 30 minutes at most: prove whether `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType:)` with the any-input event type works inside App Sandbox with no permission prompt. Use a throwaway sandboxed build outside the repo (a tiny tool or app signed with the `com.apple.security.app-sandbox` entitlement, or a Debug build of the app from your worktree with one temporary log line, built into a scratch derived-data folder). Sample once a second for about a minute: the operator is using this Mac, so you should see the value grow between inputs and drop back near zero on input. Do not ask the operator to do anything. Commit none of the spike code. Put the observed values and the verdict in your report; if the API fails (0, constant or a prompt), say so plainly: the clock is then fed only by pause/resume and phase 3 and the review will record the fallback.
3. Do the phase's remaining steps in order, tests with the code: `Reminder` and `Schedule` with validation, `ReminderSettings`, `ReminderStore`, `ActiveUseClock`, `DailySchedule`, and every test the phase lists.
4. Run the phase's Verification. Write your report to plans/reports/cook-261202-reminder-schedule-core.md on your branch and commit it.
5. Out of scope: phases 2, 3 and 4; any AppKit, timer or UI code; `Model/Item.swift`; the phase status in plan.md or the phase file (the review sets it).

Checks
- `cd apps/macos/OSWidgetKit && swift test --filter ReminderCoreTests` passes, then `swift test` passes with more than 377 tests.
- For at least two of the new tests, show they fail when the behaviour is broken (for example change the break comparison from `>=` to `>`), then restore.
- Commit messages, code comments, test names and the branch name contain no plan, phase or decision IDs.
- A flaky test: rerun it alone and report it; do not edit the test to pass. `VocabTests audioThatDoesNotStartInTimeIsSpoken` is known to fail under heavy machine load.

Rules
- Write scope: your branch and worktree, only `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/`, `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/ReminderCoreTests.swift` and your report; scratch files outside the repo. Do not touch main, the plan folder, other phases' files, the Keychain token, the App Group data (`store.json`, and do not create a real `reminders.json` there), the Worker, supabase/, crates/.
- Do not install, quit or relaunch the installed /Applications/What's up.app. If the spike launches a second app instance, quit only that instance (by its PID) and remove any LaunchServices or pluginkit registration your temp build added, as docs/setup-guide.md says.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and the spike.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, the spike method, observed values and verdict, the public API (types and method signatures), the `reminders.json` shape, what each test group covers and the two fail-before checks, test count, the report path, and any deviation from the phase with its reason. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
