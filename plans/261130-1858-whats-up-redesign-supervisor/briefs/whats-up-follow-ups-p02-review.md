# Brief: whats-up-follow-ups-p02-review

You are session "whats-up-follow-ups-p02-review". Your only job: review branch fix/offline-peek-arc-badge (phase 2, offline Peek arc with the unread badge, of the What's up follow-ups plan) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark the phase done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md and phase-02-offline-peek-arc-badge.md, and on the branch the cook report under plans/261201-1100-whats-up-follow-ups/reports/.
- Branch fix/offline-peek-arc-badge, worktree /Users/onedayin20902/personal/os-widget-offline-peek-arc-badge, head 6902a67 (commits 50fbccd fix, 6902a67 report). Main passes 351 tests in 31 suites.
- What it changes: new OSWidgetKit Theme/PeekGeometry.swift is the single source of the Peek arc, stroke, badge and clear-ring geometry; in the offline (dashed arc) state the unread badge moves to (20.5,10.5) so its clear ring no longer erases the arc end; PeekShape and PeekIconRenderer read from it; new PeekGeometryTests (4).
- Running in parallel: the phase 3 review (widget files) and the phase 5 cook (popup files); neither touches the Peek files.

Work
1. Review `git diff main...fix/offline-peek-arc-badge` for correctness against the phase's requirements and validation.
   - Offscreen render (harness outside the repo, not committed) of all six Peek states at 18 pt @1x and @2x, with and without the badge, light and dark menu bar: the offline arc whole, the badge clear of the head and hands, every other state pixel-identical to main.
2. Fix small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. In the main checkout (/Users/onedayin20902/personal/os-widget, on main; pull nothing) `git merge --no-ff fix/offline-peek-arc-badge` with a conventional merge message. If main moved (another phase merged), merge anyway and resolve conflicts in plan.md by keeping both rows' changes.
4. Mark the phase done on main in one commit: its row in plans/261201-1100-whats-up-follow-ups/plan.md "Done" and `status: done` in phase-02-offline-peek-arc-badge.md. Leave the plan's frontmatter status alone (phase 7 sets it).
5. Remove the worktree and delete the branch. Commit your report on main as its own commit: plans/261201-1100-whats-up-follow-ups/reports/review-<date>-offline-peek-arc-badge.md.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on main after the merge: at least the branch's count, all pass.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds; delete the derived data after.
- Commit messages contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit, the phase status lines in plan.md and the phase file, your report on main. Do not touch other phases' files, /Applications, running processes you did not start, the Keychain, the App Group data, the server, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only. Do not commit the operator's other untracked files.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: findings with file:line and fix commit SHAs, the merge commit SHA, the done-mark commit SHA, the report commit SHA, test count on main, the xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
