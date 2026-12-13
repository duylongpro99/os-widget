# Brief: local-reminders-p01-review

You are session "local-reminders-p01-review". Your only job: with /ak-code-review, review branch `feat/reminder-schedule-core` (phase 1 of the Local reminders plan: reminder model and schedule core), fix small findings on the branch, merge it into main locally with `--no-ff`, mark the phase done, and remove the worktree and branch. The supervisor is session "local-reminders-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1150-local-reminders/plan.md and phase-01-reminder-core.md, then phase-03-app-wiring-and-settings.md in the same folder (phase 3 is the consumer of this API; its file is untracked and exists only in the main checkout), and the cook's report plans/reports/cook-261202-reminder-schedule-core.md on the branch.
- State: main is at 2bb53cc (phase 2 merged); `cd apps/macos/OSWidgetKit && swift test` passes 393 tests in 37 suites on main. The branch has two commits, e7677b5 (code and tests) and 9e939bc (report), from 67f7e31, in worktree /Users/onedayin20902/personal/os-widget-reminder-schedule-core; the cook reports 418 tests in 41 suites on the branch (41 new). It merges cleanly with main today; expect 434 tests after the merge.
- Operator decision (2026-12-02 09:30, verbatim): "Thứ trong tuần (Đề xuất)": a time-of-day reminder is one time plus weekdays. No calendar dates.
- Supervisor decisions on the cook's deviations: accepted (1) spike result written in the cook's report; (2) `ActiveUseClock.systemIdleSeconds()` with event type `CGEventType(rawValue: ~0)` because `.null` is not the any-input type (the phase text was wrong); (3) the first tick after a break counts only from the last input; (4) `Reminder` decoding validates; (5) a `ReminderValidationError` enum with Vietnamese `.message` instead of strings. Do not undo these unless you find a defect they cause; then report it.
- The cook's spike verdict: the idle API works inside App Sandbox with no prompt (values 0.62 to 29.62 s over 60 samples, growing without input, back near 0.6 s on input).
- No other session is working on code now. Phase 3 starts after your merge and will call this API from a 30-second timer and a SwiftUI form.

Work
1. Review the diff `main...feat/reminder-schedule-core` against the phase's Design and tests. Check in particular:
   - `ActiveUseClock`: an idle stretch or pause at least as long as the break threshold resets every interval reminder; shorter idle still counts as use; ticks 30 seconds apart with idle values that straddle the threshold; time counted across a pause; a clock change backwards (now earlier than the last tick); a reminder enabled, edited or removed while the clock runs starts at zero and no stale id is returned by `due(at:)`; a changed threshold applies to the next idle stretch.
   - `systemIdleSeconds()` is the only place that touches CoreGraphics, so the package stays testable and the type stays free of timers and AppKit, as the phase requires.
   - `DailySchedule`: `nextFire` across weekday gaps and both DST directions, a time that does not exist or occurs twice on a DST day; `missedFire` bounds (`(lastCheck, now]`, grace inclusive, grace 0 never).
   - `ReminderStore`: the file shape `{"version", "settings", "reminders"}`, defaults for a missing `settings`, one bad entry dropped without losing the rest, an unknown `schedule.type` from a newer version dropped and not crashing, save is atomic and the file is written only in the `StoreLocation` directory, `nil` location stays in memory. Check what happens to a dropped entry on the next save (it is lost from the file): say in your report whether that is acceptable and why.
   - The public API is enough for phase 3 as written (runner tick, due, pause/resume, daily timers with catch-up, Settings form with validation messages). List anything phase 3 will miss.
   - The tests are real: run a quick mutation on at least two not already shown by the cook, and see them fail, then restore.
2. Fix small findings on the branch, each in its own commit with a test that fails before the fix. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Merge: `git merge --no-ff feat/reminder-schedule-core` into main in the main checkout. Run the checks below on main after the merge.
4. Mark done and correct the plan text, in one commit to main with these two explicit paths only:
   - plans/261201-1150-local-reminders/plan.md: set the phase 1 row to Done; in Risks replace the `[UNVERIFIED]` idle-detection line with the verified result (works in App Sandbox with the any-input event type `CGEventType(rawValue: ~0)`, no prompt; `.null` is wrong).
   - plans/261201-1150-local-reminders/phase-01-reminder-core.md (untracked today, so this commit adds it): `status: done`, tick the task boxes, record the spike result under the spike task, and correct the `.null` text.
   Do not change phase 3 or phase 4 files or rows; leave those two files untracked.
5. Write your review report to plans/reports/code-review-261202-reminder-schedule-core.md and commit it to main.
6. Remove the worktree /Users/onedayin20902/personal/os-widget-reminder-schedule-core and delete the branch.
7. Out of scope: phases 2, 3 and 4; `App/`; pushing; the leftover folder ~/Library/Containers/local.spike.idle (leave it).

Checks
- On main after the merge: `cd apps/macos/OSWidgetKit && swift test` passes with at least 434 tests.
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds; delete the derived data after.
- Commit messages, code comments and test names contain no plan, phase or decision IDs.
- `git worktree list` shows only the main checkout; `git branch --list 'feat/reminder-schedule-core*'` is empty.
- A flaky test: rerun it alone, record its name, and report it; do not edit the test to pass.

Rules
- Write scope: the branch, the merge on main, `plans/261201-1150-local-reminders/plan.md`, `plans/261201-1150-local-reminders/phase-01-reminder-core.md`, your report under plans/reports/. Do not touch other untracked or modified files in the main checkout (`.gitignore`, docs/tickets/, todo.md, other plans, journals): they are the operator's. Do not touch the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, quit or relaunch the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. If a signing dialog blocks xcodebuild, report BLOCKED with what the dialog says; do not try to answer it.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark commit SHA, the report commit SHA, every fix commit SHA with its finding, your verdict on each check in Work step 1 with file:line (use paths from the repo root), the mutation results, what phase 3 must know about the API, test count on main, xcodebuild result, worktree and branch removed, the report path, and anything deferred. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
