# Brief: whats-up-follow-ups-p03-review

You are session "whats-up-follow-ups-p03-review". Your only job: review branch fix/widget-accented-pills (phase 3, widget accented mode, of the What's up follow-ups plan) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark the phase done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md and phase-03-widget-accented-mode.md, and on the branch the cook report under plans/261201-1100-whats-up-follow-ups/reports/.
- Branch fix/widget-accented-pills, worktree /Users/onedayin20902/personal/os-widget-widget-accented-pills, head 77182f5 (one commit). Main passes 351 tests in 31 suites.
- What it changes: AuroraInk moves into OSWidgetKit Theme/AuroraInk.swift with accented-mode pill and check-mark styles ("Đã đọc" solid primary and accentable, "Xem chi tiết" 12% fill, check mark checkmark.circle.fill primary); ItemsWidgetView and ItemRowActions use them; full colour unchanged; new AuroraInkTests (3).
- Running in parallel: the phase 6 review (scripts/acceptance-menu-bar.sh, plan.md row 6) and the phase 5 cook (popup files). Phase 4 will later build on ItemsWidgetView.swift from this branch.

Work
1. Review `git diff main...fix/widget-accented-pills` for correctness against the phase's requirements and validation.
   - Offscreen render (harness outside the repo, not committed) of the medium and large items widgets in full colour light and dark (must equal main pixel for pixel or explain any difference) and in accented mode: the two pills distinct, the check mark clearly visible, row width unchanged.
   - The public API added to the Kit is minimal and named for what it does.
2. Fix small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. In the main checkout (/Users/onedayin20902/personal/os-widget, on main; pull nothing) `git merge --no-ff fix/widget-accented-pills` with a conventional merge message. If main moved (another phase merged), merge anyway and resolve conflicts in plan.md by keeping both rows' changes.
4. Mark the phase done on main in one commit: its row in plans/261201-1100-whats-up-follow-ups/plan.md "Done" and `status: done` in phase-03-widget-accented-mode.md. Leave the plan's frontmatter status alone (phase 7 sets it).
5. Remove the worktree and delete the branch. Commit your report on main as its own commit: plans/261201-1100-whats-up-follow-ups/reports/review-<date>-widget-accented-mode.md.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on main after the merge: at least the branch's count, all pass.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds; delete the derived data after.
- Commit messages contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit, the phase status lines in plan.md and the phase file, your report on main. Do not touch other phases' files, /Applications, running processes you did not start, the Keychain, the App Group data, the server, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only. Do not commit the operator's other untracked files.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: findings with file:line and fix commit SHAs, the merge commit SHA, the done-mark commit SHA, the report commit SHA, test count on main, the xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
