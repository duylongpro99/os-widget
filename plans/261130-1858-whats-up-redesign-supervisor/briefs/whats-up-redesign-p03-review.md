# Brief: whats-up-redesign-p03-review

You are session "whats-up-redesign-p03-review". Your only job: review branch feat/peek-menu-bar-icon (phase 3, Peek menu bar icon) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 3 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding), phase-03-peek-menu-bar-icon.md (untracked in the main checkout; read it there), the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-peek-menu-bar-icon.md (on the branch). Design: plans/reports/design-261130-1756-whats-up-redesign-demo.html (Peek direction C and its six states). docs/prd.md FR-5.
- Branch feat/peek-menu-bar-icon, worktree /Users/onedayin20902/personal/os-widget-peek-menu-bar-icon, head e94cebe (commits 46ed7ad, e94cebe), based on a6df47d. Main is at 9098aa3 (popup merged) and passes 268 tests; the branch reports 285 (258 + 27). It merges cleanly today. The widget branch feat/aurora-widgets is being reviewed in parallel and may merge first.
- Supervisor decisions on the cook's deviations (2026-11-30 19:3x), accepted unless you find a concrete defect: the "dashed outline" is a dashed arc (as in the design); extra `tilt` and `badgeLeading` (badge moves left while "!" shows in attention); no animation on the first display at launch; IdleBlinkSchedule computes its interval from `next()` instead of `Double.random(in:using:)`.
- Cook concern: nobody has looked at the drawn icon or measured CPU, because the user's installed app is running. Do this without running the app: write a throwaway script or test-only harness outside the repo (or a temporary test you do not commit) that calls PeekIconRenderer for the rest pose of each of the six states and a few animation frames, writes 18 pt @1x and @2x PNGs to a scratch dir, and look at them (Read the PNG). Compare with the design. For CPU, reason from the animator code: confirm that at most one timer exists at any time, the frame timer stops within 2 s, and no timer runs between blinks other than the single scheduled blink. Full on-screen and `top` checks stay in the final MacBook pass; do not install over /Applications/OSWidget.app and do not launch a second copy.
- Running in parallel: whats-up-redesign-p07-review (widgets: apps/macos/Widget/*, OSWidgetKit/Widget/*, App/Widget/*). If main has moved when you merge, just `git merge --no-ff` and resolve.

Work
1. Review `git diff main...feat/peek-menu-bar-icon` for correctness: `MenuBarIconState.resolve` priority attention > offline > new > quiet > unread > idle with the exact status mapping of phase 3 step 1, and `showsBadge` whenever unread > 0; "new" starts from the store's announcement serial (the popup's trigger) and plays 3 times then rests in the unread pose; Reduce Motion shows rest poses only and runs no timer; the idle blink every 2–3 min (random, injectable); template image so it follows the menu bar tint; frames cached per state; accessibility description "What's up" plus the status message and "có mục chưa đọc"; timers invalidated when the controller goes away. Tests are real: mutate the priority order or the blink interval and confirm a test fails, then revert.
2. Render and inspect the icon as described above; report what you saw per state and any defect.
3. Fix small findings yourself on the branch, each as its own commit with a test where it is behaviour. A finding that needs an operator decision: report it with your recommendation and do not merge.
4. Run the checks below on the branch. Then in the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff feat/peek-menu-bar-icon` with a conventional merge message.
5. On main mark phase 3 done: its row in plans/261130-1152-whats-up-redesign/plan.md to "Done", and `status: done` in phase-03-peek-menu-bar-icon.md (untracked on main; commit it), noting the on-screen, Reduce Motion and CPU checks moved to the final MacBook pass. Commit that, with your report, as its own commit on main.
6. Remove the worktree (`git worktree remove`) and delete the branch.
7. Out of scope: other phases.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch and again on main after the merge: all pass; on main the count is ≥ 268 + 27 plus whatever else was merged meanwhile.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds.
- Commit messages and new files contain no plan, phase or decision IDs. No throwaway render harness is committed.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md, phase-03-peek-menu-bar-icon.md and your report only), scratch files outside the repo. Do not touch docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/, or p07's branch and worktree.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's other untracked files in the main checkout.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-peek-menu-bar-icon.md in Vietnamese, committed on main.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings with file:line and the fix commit SHA for each, what the rendered icons showed, the timer reasoning, the mutation check result, the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the clean xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
