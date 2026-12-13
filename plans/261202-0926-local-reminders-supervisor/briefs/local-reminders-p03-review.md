# Brief: local-reminders-p03-review

You are session "local-reminders-p03-review". Your only job: with /ak-code-review, review branch `feat/reminder-runner-and-settings` (phase 3 of the Local reminders plan: app wiring and Settings UI), fix small findings on the branch, merge it into main locally with `--no-ff`, mark the phase done, and remove the worktree and branch. The supervisor is session "local-reminders-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1150-local-reminders/plan.md (Decisions, Non-goals, Success Criteria), /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/phase-03-app-wiring-and-settings.md (untracked, only in the main checkout), the two earlier review reports plans/reports/code-review-261202-reminder-schedule-core.md and plans/reports/code-review-261202-local-reminder-items.md, and the cook's report plans/reports/cook-261202-reminder-runner-and-settings.md on the branch.
- State: main is at 3511b8e (phases 1 and 2 merged); the full test suite passes 438 tests in 42 suites on main. The branch has five commits (72097d5 kit helpers, 0d1ee8f runner, 341a16f settings, 8e2fcda menu, abfb2aa report) in worktree /Users/onedayin20902/personal/os-widget-reminder-runner-and-settings; the cook reports 458 tests in 43 suites and Debug and Release builds that succeeded. It merges cleanly with main today.
- Operator decisions, all in the plan: "Nhắc nhở" tab in the Settings window with the connection fields unchanged on a "Kết nối" tab; two editable thresholds; reminders have their own "Nhắc nhở" popup toggle; one time plus weekdays for a time-of-day reminder.
- Supervisor decisions on the cook's deviations: accepted (1) one timer for the earliest time-of-day fire instead of one per reminder; (2) pure decision logic in `ReminderScheduler` and `ScheduleSummary` under OSWidgetKit with tests; (3) the "Nhắc nhở" menu entry is always shown, so the toggle exists before the first fire; (4) the app was not launched by the cook (the launched checks belong to phase 4). Two deviations are yours to judge against the plan's success criteria, fix if wrong, and explain in your report:
  - the active-use count runs on `ContinuousClock`: confirm it keeps the pause and break behaviour phase 1 tested (time asleep counts as a break; a clock change neither adds use nor loses it);
  - a time-of-day fire up to 60 seconds late still fires when the catch-up window is 0. The plan says 0 means no catch-up for a fire missed while asleep; a timer that is a few seconds late is not a missed fire. Check the 60-second rule cannot turn a wake from sleep into a catch-up when the window is 0.
- No other session is working on code now.

Work
1. Review the diff `main...feat/reminder-runner-and-settings` against the phase's Design. Check in particular:
   - `ReminderRunner` (apps/macos/App/Reminders/ReminderRunner.swift): the three pause sources and three resume sources can arrive in any order and more than once (display sleeps, then lock, then system sleep; display wakes while the screen is still locked). Decide whether a resume at display wake before unlock can count lock-screen time as use or drop a break, and whether a pause without a matching resume can leave the clock stopped for good.
   - The 30-second timer: tolerance, run-loop mode, App Nap prevention and its energy cost, the timer and observers released when the runner goes away, everything on the main actor.
   - Time-of-day: reschedule after each fire, on wake, on clock and time-zone change; catch-up fires once, never twice for the same occurrence, also after an app restart; `lastCheck` handling at launch (no fire for times before the app started unless the plan asks for it).
   - Live edits: add, edit, enable, disable and delete take effect without a restart; edit calls `updateReminderItem`, delete calls `removeReminderItem`, both reset the reminder's schedule state; a disabled reminder never fires.
   - Fire path: `store.fireReminder(id:title:text:)` only; logs carry kind and id, never title or text.
   - Settings: the "Kết nối" tab is the old form unchanged, including its Save behaviour and window width; the "Nhắc nhở" tab's validation uses `ReminderValidationError.message`; minutes and threshold ranges match `Reminder` and `ReminderSettings`; weekday order and labels are right for Vietnamese (T2 to CN) and map to `Calendar` weekday numbers 1 to 7 correctly.
   - Status menu: popup toggles use `popupKey`; the `reminder` entry is titled "Nhắc nhở"; toggling it writes the setting `PopupPolicy` reads.
   - The tests are real: run a quick mutation on at least two of the new `ReminderSchedulerTests` and see them fail, then restore.
2. Verify the UI without launching the app: offscreen renders of both tabs and the add/edit sheet in light and dark with a scratch harness outside the repo; look at them yourself.
3. Fix small findings on the branch, each in its own commit, with a test that fails before the fix wherever the logic is testable. A finding that needs an operator decision: report it with your recommendation and do not merge.
4. Merge: `git merge --no-ff feat/reminder-runner-and-settings` into main in the main checkout. Run the checks below on main after the merge.
5. Mark done, in one commit to main with these two explicit paths only: plans/261201-1150-local-reminders/plan.md (phase 3 row to Done) and plans/261201-1150-local-reminders/phase-03-app-wiring-and-settings.md (untracked today, so this commit adds it: `status: done`, tick the task boxes, and note under Verification that the launched smoke check moved to phase 4). Do not change the phase 4 file or row; leave that file untracked.
6. Write your review report to plans/reports/code-review-261202-reminder-runner-and-settings.md and commit it to main. Include a short list "phase 4 must check on the device".
7. Remove the worktree and delete the branch.
8. Out of scope: phase 4 (install, on-device checks, docs/architecture.md, docs/setup-guide.md); pushing.

Checks
- Run every heavy command through the machine-wide lock: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command line>'`. It waits while another session holds the lock and exits with the command's exit code; exit 75 or 73 means the command did not run: report that, do not run it without the lock. A filtered `swift test --filter ...` run does not need it.
- On main after the merge: `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` passes with at least 458 tests.
- `heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Release -allowProvisioningUpdates -derivedDataPath <scratch dir> build'` succeeds with no new warnings from this phase's files; delete the derived data after, and remove any LaunchServices or pluginkit registration your build added, as docs/setup-guide.md says.
- `git grep -n "eventType: .null" -- apps/macos` is empty.
- Commit messages, code comments and test names contain no plan, phase or decision IDs.
- `git worktree list` shows only the main checkout; `git branch --list 'feat/reminder-runner-and-settings*'` is empty.
- A flaky test: rerun it alone, record its name and report it; do not edit the test to pass.

Rules
- Write scope: the branch, the merge on main, `plans/261201-1150-local-reminders/plan.md`, `plans/261201-1150-local-reminders/phase-03-app-wiring-and-settings.md`, your report under plans/reports/. Do not touch other untracked or modified files in the main checkout (`.gitignore`, docs/tickets/, todo.md, other plans, journals): they are the operator's. Do not touch the Keychain token, the App Group data (`store.json`; do not create a real `reminders.json`), the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app, including the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. A codesign dialog asking for the login keychain password may appear during xcodebuild; only the operator can answer it. If the build waits on it for more than a few minutes, tell the supervisor and go on with what does not need the build.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark commit SHA, the report commit SHA, every fix commit SHA with its finding, your verdict on each check in Work step 1 and on the two deviations, with file:line written as paths from the repo root, the mutation results, what the renders showed, test count on main, the Release build result, worktree and branch removed, the report path, the list phase 4 must check on the device, and anything deferred. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
