# Brief: whats-up-redesign-p04-review

You are session "whats-up-redesign-p04-review". Your only job: review branch feat/arrival-greeting (phase 4, arrival greeting popup) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 4 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding), phase-04-arrival-greeting-popup.md (untracked in the main checkout; read it there), the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-arrival-greeting-popup.md (on the branch). Design: plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html and design-261130-1756-whats-up-redesign-demo.html (the "What's up!" greeting). docs/prd.md FR-6, FR-7, FR-8, FR-10a.
- Branch feat/arrival-greeting, worktree /Users/onedayin20902/personal/os-widget-arrival-greeting-popup, head 1249f55 (commits 25a1487, 1249f55), based on a6df47d. Main is at a6df47d now and passes 258 tests; the branch reports 268 (258 + 10). It merges cleanly today.
- Supervisor decisions (2026-11-30 19:24): the close button moved into the Aurora band and the popup is 32 px narrower: accepted unless you find a concrete defect (e.g. the close button no longer reachable, or the "+N" row clipped). Manual checks that need the installed app move to the final MacBook pass; do not install over /Applications/OSWidget.app.
- Running in parallel: whats-up-redesign-p03-cook (menu bar icon: OSWidgetKit/MenuBar/*, App/MenuBar/*) and whats-up-redesign-p07-cook (widgets: apps/macos/Widget/*, OSWidgetKit/Widget/*, App/Widget/*), each on its own branch. If main has moved when you merge, just `git merge --no-ff` and resolve; you resolve any conflict in your files.

Work
1. Review `git diff main...feat/arrival-greeting` for correctness: greeting lines per kind exactly as phase 4 step 1; the opener never repeats the previous one (and works when there is no previous); the random source is injectable; the popup still never takes focus (non-activating panel, no `makeKey`/`activate`), no sound, one popup, the "+N" row, closing does not mark read; the countdown bar truly pauses while hovering and resumes after, and is driven by the existing PopupCountdown (no second timer); the observable model and timers are released when the popup closes; light and dark use the palette from ThemeClock. Tests are real: mutate the no-repeat rule and confirm a test fails, then revert.
2. Fix small findings yourself on the branch, each as its own commit with a test where it is behaviour. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Run the checks below on the branch. Then in the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff feat/arrival-greeting` with a conventional merge message.
4. On main mark phase 4 done: its row in plans/261130-1152-whats-up-redesign/plan.md to "Done", and `status: done` in phase-04-arrival-greeting-popup.md (untracked on main; commit it), noting that the manual checks moved to the final MacBook pass. Commit that, with your report, as its own commit on main.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: other phases.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch and again on main after the merge: count ≥ 268 plus whatever else was merged meanwhile, all pass; PopupPolicyTests unchanged.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds.
- Commit messages and new files contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md, phase-04-arrival-greeting-popup.md and your report only). Do not touch docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/, or the parallel sessions' branches and worktrees.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's other untracked files in the main checkout.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-arrival-greeting-popup.md in Vietnamese, committed on main.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings with file:line and the fix commit SHA for each, the mutation check result, the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the clean xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
