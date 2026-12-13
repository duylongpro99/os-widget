# Brief: reminder-diagnostics-cook

You are session "reminder-diagnostics-cook". Your only job: with /ak-cook, add the reminder runner's missing diagnostic log lines and fix its false `reminder.tick_late` line, on your own branch and worktree. You do NOT merge to main. The supervisor is session "local-reminders-supervisor". A later session, "reminder-diagnostics-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/reports/debug-261202-interval-reminder-stall.md (the diagnosis this work comes from: sections on tick_late, the proposed log lines and the tests), `apps/macos/App/Reminders/ReminderRunner.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift` and their tests.
- State: main is at 38b6b97; the full suite passes 469 tests in 43 suites.
- What happened: an interval reminder went silent on the installed app. The diagnosis proved it had been switched off in Settings, and that nothing in the log shows a toggle, a pause or a resume, so a verify session misread it as a stall. The log also printed `reminder.tick_late gap_s=311` after a normal sleep: a tick between willSleep and the real sleep cleared `pausedSinceLastTick`.
- Supervisor decisions: the optional lock-state self-heal from the report is NOT part of this work. No behaviour of firing, pausing or counting changes.
- Running in parallel: "local-reminders-p04-verify" owns the installed app, docs/ and plans/261201-1150-local-reminders/. Do not touch those. Other sessions share this machine, also ones you do not know about.

Work
1. Create your own branch and worktree from current main (branch name with no IDs, e.g. fix/reminder-diagnostics; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-reminder-diagnostics).
2. tick_late: add `public var isPaused: Bool` to `ReminderScheduler` (true while any pause reason is set) and make the runner keep `pausedSinceLastTick` true for a tick that runs while paused, so a tick between willSleep and the sleep cannot produce a late-tick line after the wake. First write the scheduler test the report names (pause state stays until every reason ends); it fails before the change.
3. Log lines, category `reminder`, ids and numbers only, never a title or text, all `privacy: .public`:
   - `reminder.changed id= enabled= kind=` for each reminder added, edited, enabled or disabled; `reminder.removed id=`; `reminder.settings break_min= catchup_min=` when a threshold changes. Emit them in `remindersChanged`, only for what actually changed.
   - `reminder.pause reason= reasons= idle_s=` and `reminder.resume reason= reasons= counting=` in `pause` and `resume` (`reasons` = the set after the call; `counting` = not paused and at least one interval reminder tracked).
   - `reminder.heartbeat paused= reasons= tracked= max_elapsed_s=` at `.info` on every 10th tick and at `.debug` on the others.
   Expose from the scheduler only the read-only values these lines need; keep what is pure in OSWidgetKit and unit-test it (for example the diff of old and new reminders, the heartbeat values).
4. Add the regression test of the real sequence from the report (lock, display sleep, willSleep, a tick before the sleep, a tick during DarkWake, didWake, display wake, unlock, then use): counting resumes and the interval reminder fires. It passes today; keep it as a guard.
5. Each change is its own commit. Write your report to plans/reports/cook-261202-reminder-diagnostics.md on your branch and commit it.
6. Out of scope: the self-heal, the popup, Settings views, docs/, the plan files, any change to when a reminder fires.

Checks
- Run heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command line>'`, started with `run_in_background` (it waits up to 30 minutes for another session's heavy run; exit 75 or 73 means it did not run: report it, do not run the command bare). A filtered `swift test --filter ...` runs without it.
- `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` passes with more than 469 tests; no existing test is edited to pass.
- `heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build'` succeeds; delete the derived data after and remove any LaunchServices or pluginkit registration your build added, as docs/setup-guide.md says.
- `git diff main...HEAD --stat` shows only files under `apps/macos/App/Reminders/`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/`, `apps/macos/OSWidgetKit/Tests/` and your report.
- Commit messages, code comments, test names and the branch name contain no plan, phase or decision IDs.
- A flaky test: rerun it alone, record its name and report it; do not edit the test to pass.

Rules
- Write scope: your branch and worktree, the paths in the diff check above, your report; scratch files outside the repo. Do not touch main, docs/, the plan folder, the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app, including the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data. Start no second heavy command while one of yours is running.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. A codesign dialog asking for the login keychain password may appear during xcodebuild; only the operator can answer it: if the build waits on it for more than a few minutes, tell the supervisor and go on.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, the tick_late change with file:line (paths from the repo root) and its fail-before result, each log line with the file:line that emits it and an example of its output, the tests added, test count, xcodebuild result, the report path, and what must be checked on the installed app. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
