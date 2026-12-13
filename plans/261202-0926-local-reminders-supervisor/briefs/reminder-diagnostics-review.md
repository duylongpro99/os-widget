# Brief: reminder-diagnostics-review

You are session "reminder-diagnostics-review". Your only job: with /ak-code-review, review branch `fix/reminder-diagnostics` (reminder diagnostic log lines and the late-tick fix), fix small findings on the branch, merge it into main locally with `--no-ff`, and remove the worktree and branch. The supervisor is session "local-reminders-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/reports/debug-261202-interval-reminder-stall.md (the diagnosis this work comes from), the cook's report plans/reports/cook-261202-reminder-diagnostics.md on the branch, `apps/macos/App/Reminders/ReminderRunner.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift`, `ActiveUseClock.swift` and the new `ReminderDiagnostics.swift` in the same folder, and their tests.
- State: main is at 38b6b97; the full suite passes 469 tests in 43 suites. The branch has five commits from 38b6b97: ee46eb9 (late-tick fix + test), 7595f39 (ReminderDiagnostics, read-only values, 7 tests), d615278 (regression test of the lock, sleep, DarkWake, unlock sequence), 5dbb4ae (log lines wired into the runner), 6815861 (report), in worktree /Users/onedayin20902/personal/os-widget-reminder-diagnostics. The cook reports 478 tests in 44 suites and a Debug build that succeeded.
- Supervisor decisions: the optional lock-state self-heal from the diagnosis is not part of this work; when a reminder fires, pauses or counts must not change at all.
- Running in parallel: "local-reminders-p04-verify" verifies the installed app and commits docs, an acceptance report and plan files to main. Its files (docs/architecture.md, docs/setup-guide.md, plans/261201-1150-local-reminders/) are not yours; whoever merges second onto a moved main just merges, the files are disjoint. Other sessions share this machine, also ones you do not know about.

Work
1. Review the diff `main...fix/reminder-diagnostics`. Check in particular:
   - No behaviour change: the fire, pause, resume and count paths return the same values as on main; the new scheduler and clock members are read-only.
   - The late-tick fix: a tick while paused keeps the guard set, so no `reminder.tick_late` line follows a sleep; a real late tick with no pause is still reported.
   - Every log line carries ids and numbers only (no title, no text), is `privacy: .public` on purpose, and is emitted once per event: `reminder.changed` only for a reminder that actually changed (added, edited, enabled, disabled), `reminder.removed`, `reminder.settings` only when a threshold changed, `reminder.pause` and `reminder.resume` with the reason set after the call, the heartbeat at `.info` on every 10th tick and `.debug` otherwise.
   - Cost: what the heartbeat builds on every 30 s tick is cheap, and the string for a `.debug` line is not a measurable cost for a menu-bar app that must stay near idle.
   - The tests are real: run a quick mutation on at least two of the new tests and see them fail, then restore.
2. Fix small findings on the branch, each in its own commit with a test that fails before the fix. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Merge: `git merge --no-ff fix/reminder-diagnostics` into main in the main checkout. Run the checks below on main after the merge.
4. Write your review report to plans/reports/code-review-261202-reminder-diagnostics.md and commit it to main. No plan or phase file changes: this work belongs to no phase row.
5. Remove the worktree and delete the branch.
6. Out of scope: docs/, the plan folder, the installed app, pushing.

Checks
- Run heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command line>'`, started with `run_in_background` (it waits up to 30 minutes for another session's heavy run; exit 75 or 73 means it did not run: report it, do not run the command bare). A filtered `swift test --filter ...` runs without it.
- On main after the merge: `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` passes with at least 478 tests.
- `heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Release -allowProvisioningUpdates -derivedDataPath <scratch dir> build'` succeeds; delete the derived data after and remove any LaunchServices or pluginkit registration your build added, as docs/setup-guide.md says. A hook blocks commands whose path contains the word "build": clean up with `find` on the scratch folder and do not edit .ckignore.
- Commit messages, code comments and test names contain no plan, phase or decision IDs.
- `git worktree list` shows only the main checkout; `git branch --list 'fix/reminder-diagnostics*'` is empty.
- A flaky test: rerun it alone, record its name and report it; do not edit the test to pass.

Rules
- Write scope: the branch, the merge on main, your report under plans/reports/. Do not touch other untracked or modified files in the main checkout (`.gitignore`, docs/, the plan folder, todo.md, other plans, journals). Do not touch the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app, including the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses. Start no second heavy command while one of yours is running.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. A codesign dialog asking for the login keychain password may appear during xcodebuild; only the operator can answer it: if the build waits on it for more than a few minutes, tell the supervisor and go on.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: the merge SHA, the report commit SHA, every fix commit SHA with its finding, your verdict on each check in Work step 1 with file:line written as full paths from the repo root (starting with apps/), the mutation results, test count on main, the Release build result, worktree and branch removed, the report path, what must be checked on the installed app, and anything deferred. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
