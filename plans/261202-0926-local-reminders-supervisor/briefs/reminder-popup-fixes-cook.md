# Brief: reminder-popup-fixes-cook

You are session "reminder-popup-fixes-cook". Your only job: with /ak-cook, fix two defects of local reminders that the on-device check found, on your own branch and worktree. You do NOT merge to main. The supervisor is session "local-reminders-supervisor". A later session, "reminder-popup-fixes-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1150-local-reminders/plan.md (Outcome, Decisions, Success Criteria), plans/reports/code-review-261202-local-reminder-items.md and plans/reports/code-review-261202-reminder-runner-and-settings.md, then `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift` (`fireReminder`, `announce`), `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift`, `apps/macos/App/Reminders/ReminderRunner.swift`, `apps/macos/App/Popup/PopupController.swift` and `PopupContentView.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/PopupPolicy.swift`, and the views that draw an item's summary and body in the list, the detail window and the widget.
- State: main is at 73358d2; the full test suite passes 464 tests in 43 suites. The Release build of 73358d2 is installed and running in /Applications/What's up.app.
- The two defects, observed on the installed app by session local-reminders-p04-verify today:
  1. When two reminders fire on the same tick, only the popup of the later one shows, with `others=0` in the `popup.shown` log line (example at 10:26:51). Expected: one popup for the tick that shows one reminder and counts the other as "others", exactly as a sync round that brings two new items does (`announce` is called once per round with all new items).
  2. The popup prints a reminder's text twice, once from `summary` and once from `body.text`. `fireReminder` sets both to the same text. Expected: the text appears exactly once on every surface that shows the row (popup, list row collapsed and expanded, detail window, widget small, medium and large), and a reminder with empty text shows only its title with no empty gap.
- Running in parallel: "local-reminders-p04-verify" is verifying the installed app and editing docs/architecture.md, docs/setup-guide.md and the plan folder on main. Do not touch those files, the installed app, or its data. Between 11:23 and 11:40 the operator locks and sleeps this Mac for that check: expect your session to pause; a command cut off by sleep is simply run again.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. fix/reminder-popup-once; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-reminder-popup-once).
2. Prove each cause first with a test that fails today (store or scheduler level for defect 1; for defect 2 a test on what `fireReminder` stores plus a read of each view to see which field it draws).
3. Fix each defect in its own commit, cause-aligned and small. For defect 1 the reminders due on one tick must reach the store as one announcement; keep `fireReminder(id:title:text:)` working for a single fire. For defect 2 choose what `fireReminder` and `updateReminderItem` store so that every surface shows the text once; do not special-case local rows in the views unless no stored shape works, and say why if you do. Server items must look exactly as before.
4. Verify without launching the app: tests, and offscreen renders of the popup (one reminder with text, one without, two fired together), a list row and the widget row for a local reminder, with a scratch harness outside the repo; look at the images yourself.
5. Write your report to plans/reports/cook-261202-reminder-popup-once.md on your branch and commit it.
6. Out of scope: anything else in the popup, snooze, sound, the docs, the plan files.

Checks
- Run heavy commands through the machine-wide lock: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command line>'` (exit 75 or 73 means it did not run: report it). A filtered `swift test --filter ...` run does not need it.
- `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` passes with more than 464 tests; existing tests are not edited to pass, except a test that asserts the old stored shape of a fired row, which you change and name in your report.
- `heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build'` succeeds; delete the derived data after and remove any LaunchServices or pluginkit registration your build added, as docs/setup-guide.md says.
- Commit messages, code comments, test names and the branch name contain no plan, phase or decision IDs.
- A flaky test: rerun it alone, record its name and report it; do not edit the test to pass.

Rules
- Write scope: your branch and worktree, only files under `apps/macos/` that the two fixes need and their tests, and your report; scratch files outside the repo. Do not touch main, docs/, the plan folder, the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app, including the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. A codesign dialog asking for the login keychain password may appear during xcodebuild; only the operator can answer it: if the build waits on it for more than a few minutes, tell the supervisor and go on.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, the proven cause of each defect with file:line (paths from the repo root), the fix and the stored shape you chose with the reason, the tests and their fail-before results, what the renders showed per surface, test count, xcodebuild result, the report path, and what must be rechecked on the installed app. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
