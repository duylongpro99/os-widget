# Brief: local-reminders-p02-review

You are session "local-reminders-p02-review". Your only job: with /ak-code-review, review branch `feat/local-reminder-items` (phase 2 of the Local reminders plan: local reminder items in the store), fix small findings on the branch, merge it into main locally with `--no-ff`, mark the phase done, and remove the worktree and branch. The supervisor is session "local-reminders-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/plan.md and phase-02-local-reminder-items.md in the same folder (the plan folder is untracked on main; it exists only in the main checkout), docs/architecture.md §3.2 and §4.1, and the cook's report plans/reports/cook-261202-local-reminder-items.md on the branch.
- State: main is at 67f7e31; `cd apps/macos/OSWidgetKit && swift test` passes 377 tests in 36 suites on main. The branch has one commit, 719d594, in worktree /Users/onedayin20902/personal/os-widget-local-reminder-items; the cook reports 393 tests in 37 suites and a Debug xcodebuild that succeeded. It merges cleanly with main today.
- Supervisor decisions on the cook's deviations: accepted (1) the row id uses the lowercased UUID, (2) `fireReminder` sets `summary` to the text because the model requires a summary, (3) `updateReminderItem` does nothing for a reminder that has not fired. Do not change these unless you find a defect they cause; then report it.
- Running in parallel: "local-reminders-p01-cook" on its own branch adds only new files under `Sources/OSWidgetKit/Reminders/` and `ReminderCoreTests.swift`. It does not merge. Phase 3 will call `fireReminder(id:title:text:)`, `updateReminderItem(id:title:text:)`, `removeReminderItem(id:)`, `Item.isLocal`, `Item.popupKey`: keep these names and signatures.

Work
1. Review the diff `main..feat/local-reminder-items` against the phase's Design and tests. Check in particular:
   - `replaceAll` (ItemStore.swift:142 on the branch) now also drops a second server item with the same id (`seen.insert`). Decide whether that changes behaviour for real server lists and whether an existing test covers the old behaviour; keep it only if it is safe, otherwise restore the server list unchanged and filter only `isLocal`.
   - Local rows after `replaceAll`: order in the list and widget (`newestFirst` sorting), and `reapplyQueue()` never touching them.
   - `enqueue` short-circuit (:274): read, unread and delete on a local row; the guard above it means a deleted local row takes no action until the next fire, which the phase wants. Confirm no other path puts a local id into `queue` or into a request (`SyncEngine`, the widget action inbox, `drain`).
   - `fireReminder` on a row with a pending state (read, deleted): comes back unread, one row, new announcement serial.
   - The row survives a reload from `store.json` and `StoreReader` (widget) sees it.
   - `PopupPolicy` with `popupKey`: `notification` off still shows a reminder, `reminder` off suppresses with reason `kind`.
   - The tests are real: run a quick mutation on at least two (for example revert the `replaceAll` filter, revert the short-circuit) and see them fail, then restore.
2. Fix small findings on the branch, each in its own commit with a test that fails before the fix. A finding that needs an operator decision (scope, behaviour the plan does not settle): report it with your recommendation and do not merge.
3. Merge: `git merge --no-ff feat/local-reminder-items` into main in the main checkout. Run the checks below on main after the merge.
4. Mark done: in plans/261201-1150-local-reminders/plan.md set the phase 2 row to Done, and in phase-02-local-reminder-items.md set `status: done` and tick the task boxes. Do not change any other phase's row or file. Commit only these two files to main (`git add` the two explicit paths; they are untracked today, so this commit adds them; leave phase-01, phase-03 and phase-04 files untracked for their own reviews).
5. Write your review report to plans/reports/code-review-261202-local-reminder-items.md and commit it to main.
6. Remove the worktree /Users/onedayin20902/personal/os-widget-local-reminder-items and delete the branch.
7. Out of scope: phases 1, 3 and 4; `App/`; pushing.

Checks
- On main after the merge: `cd apps/macos/OSWidgetKit && swift test` passes with at least 393 tests.
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds; delete the derived data after.
- Commit messages, code comments and test names contain no plan, phase or decision IDs.
- `git worktree list` shows only the main checkout plus other sessions' worktrees; `git branch --list 'feat/local-reminder-items*'` is empty.
- A flaky test: rerun it alone and report it; do not edit the test to pass. `VocabTests audioThatDoesNotStartInTimeIsSpoken` is known to fail under heavy machine load.

Rules
- Write scope: the branch, the merge on main, `plans/261201-1150-local-reminders/plan.md`, `plans/261201-1150-local-reminders/phase-02-local-reminder-items.md`, your report under plans/reports/. Do not touch other untracked or modified files in the main checkout (`.gitignore`, docs/tickets/, todo.md, other plans, journals): they are the operator's. Do not touch the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, quit or relaunch the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark commit SHA, the report commit SHA, every fix commit SHA with its finding, your verdict on each check in Work step 1 with file:line, the mutation results, test count on main, xcodebuild result, worktree and branch removed, the report path, and anything deferred. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
