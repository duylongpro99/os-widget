# Brief: reminder-popup-fixes-review

You are session "reminder-popup-fixes-review". Your only job: with /ak-code-review, review branch `fix/reminder-popup-once` (two popup fixes for local reminders), fix small findings on the branch, merge it into main locally with `--no-ff`, and remove the worktree and branch. The supervisor is session "local-reminders-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: the cook's report plans/reports/cook-261202-reminder-popup-once.md on the branch, plans/261201-1150-local-reminders/plan.md (Outcome, Success Criteria), `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift`, `apps/macos/App/Reminders/ReminderRunner.swift`, `apps/macos/App/Popup/PopupController.swift`, and the views the report names (`NotificationCardView.swift`, `ItemDetailContent.swift`, the list row and the widget's `CompactCardView`).
- State: main is at 505a993 (a docs commit by local-reminders-p04-verify on top of 73358d2); the full test suite passes 464 tests in 43 suites on main. The branch has three commits from 505a993: 24c2e50 (reminders due on one tick announced together through a new `ItemStore.fireReminders(_:)`), 87e9f93 (a fired row stores `summary: ""` and the text only in `body.text`), d5d5cf5 (report), in worktree /Users/onedayin20902/personal/os-widget-reminder-popup-once. The cook reports 469 tests in 43 suites and a Debug build that succeeded.
- The defects, seen on the installed app today: two reminders firing on one tick showed only the later popup with `others=0`; the popup printed a reminder's text twice.
- Supervisor decisions on the cook's concerns: the standard padding of an expanded card or detail window with no content stays as it is; the widget printing raw markdown is existing behaviour and goes to follow-ups. Do not change either.
- Running in parallel: "local-reminders-p04-verify" verifies the installed app and commits docs, an acceptance report and plan files to main. Its files (docs/architecture.md, docs/setup-guide.md, plans/261201-1150-local-reminders/) are not yours; whoever merges second onto a moved main just merges, the files are disjoint. Between 11:23 and 11:40 the operator locks and sleeps this Mac for that check: expect your session to pause; a command cut off by sleep is simply run again.

Work
1. Review the diff `main...fix/reminder-popup-once`. Check in particular:
   - `fireReminders`: one save and one announcement for the whole batch; rows keep the order and newest-first rule; an empty batch announces nothing and does not bump the serial; a reminder in the batch whose row was deleted or read comes back unread; `fireReminder(id:title:text:)` still behaves as before for one reminder.
   - The runner fires interval and time-of-day reminders that are due at the same moment in one batch, including the fire-before-sleep path and the catch-up on wake.
   - `summary: ""`: every place that reads `summary` (list row, expanded card, detail, widget small, medium and large, popup, any search or accessibility label, any `isEmpty` rule that hides an item or draws a placeholder) behaves well with an empty summary; server items are unchanged; `updateReminderItem` stores the same shape; a row stored by the installed build with the old shape (summary equal to the text) is handled: say what the user sees until its next fire and whether that is acceptable.
   - The tests are real: run a quick mutation on at least two of the five new tests and see them fail, then restore.
2. Verify the surfaces without launching the app: offscreen renders of the popup (one reminder with text, one without, two together), the list row and the widget rows; look at them yourself.
3. Fix small findings on the branch, each in its own commit with a test that fails before the fix. A finding that needs an operator decision: report it with your recommendation and do not merge.
4. Merge: `git merge --no-ff fix/reminder-popup-once` into main in the main checkout. Run the checks below on main after the merge.
5. Write your review report to plans/reports/code-review-261202-reminder-popup-once.md and commit it to main. No plan or phase file changes: this fix belongs to no phase row.
6. Remove the worktree and delete the branch.
7. Out of scope: docs/, the plan folder, the installed app, pushing.

Checks
- Run heavy commands through the machine-wide lock: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command line>'` (exit 75 or 73 means it did not run: report it). A filtered `swift test --filter ...` run does not need it.
- On main after the merge: `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` passes with at least 469 tests.
- `heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Release -allowProvisioningUpdates -derivedDataPath <scratch dir> build'` succeeds; delete the derived data after and remove any LaunchServices or pluginkit registration your build added, as docs/setup-guide.md says.
- Commit messages, code comments and test names contain no plan, phase or decision IDs.
- `git worktree list` shows only the main checkout; `git branch --list 'fix/reminder-popup-once*'` is empty.
- A flaky test: rerun it alone, record its name and report it; do not edit the test to pass.

Rules
- Write scope: the branch, the merge on main, your report under plans/reports/. Do not touch other untracked or modified files in the main checkout (`.gitignore`, docs/, the plan folder, todo.md, other plans, journals). Do not touch the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app, including the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. A codesign dialog asking for the login keychain password may appear during xcodebuild; only the operator can answer it: if the build waits on it for more than a few minutes, tell the supervisor and go on.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: the merge SHA, the report commit SHA, every fix commit SHA with its finding, your verdict on each check in Work step 1 with file:line written as paths from the repo root, the mutation results, what the renders showed, test count on main, the Release build result, worktree and branch removed, the report path, what must be rechecked on the installed app, and anything deferred. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
