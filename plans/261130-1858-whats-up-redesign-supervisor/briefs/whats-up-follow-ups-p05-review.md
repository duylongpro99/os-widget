# Brief: whats-up-follow-ups-p05-review

You are session "whats-up-follow-ups-p05-review". Your only job: review branch perf/popup-countdown-bar (phase 5, popup countdown bar, of the What's up follow-ups plan) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark the phase done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md and phase-05-popup-countdown-bar.md, and on the branch the cook report under plans/261201-1100-whats-up-follow-ups/reports/.
- Branch perf/popup-countdown-bar, worktree /Users/onedayin20902/personal/os-widget-popup-countdown-bar, head e37b20d (commits 109f3cc perf, e37b20d report). Main passes 351 tests in 31 suites.
- What it changes: new OSWidgetKit Popup/CountdownBarMotion.swift (running/held/hidden) with 6 tests; in App/Popup/PopupContentView.swift the CountdownBar becomes an NSViewRepresentable whose layer runs a CABasicAnimation on transform.scale.x, restarted only when the motion changes. Cook measured the OSWidget popup CPU baseline at 12.49% (Release) and, on a temp Debug build, 0.6% with the layer vs 5.1% with the old bar; WindowServer looked about 8 points higher on Debug (noisy).
- Running in parallel: the phase 1 cook (app rename; it owns /Applications, project.yml, docs and scripts). After you merge, phase 1 will merge second; you do not touch its files.

Work
1. Review `git diff main...perf/popup-countdown-bar` for correctness against the phase's requirements and validation.
   - Correctness of the layer animation: pause (pointer inside) freezes the bar at the right fraction, resume continues from it with the remaining duration, expiry ends at zero, no restart on unrelated popup redraws, the layer follows the popup size and light/dark/palette colours, Reduce Motion behaviour matches the old bar. Use a test or an offscreen/hosted harness outside the repo; do not commit it.
   - Look for a cause of the WindowServer increase in the code (e.g. the layer redrawing or an animation that never ends) and say whether it is real or noise; the final Release measurement is phase 7.
   - Do not quit, install or relaunch /Applications apps: the phase 1 cook is installing the renamed app now.
2. Fix small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. In the main checkout (/Users/onedayin20902/personal/os-widget, on main; pull nothing) `git merge --no-ff perf/popup-countdown-bar` with a conventional merge message. If main moved (another phase merged), merge anyway and resolve conflicts in plan.md by keeping both rows' changes.
4. Mark the phase done on main in one commit: its row in plans/261201-1100-whats-up-follow-ups/plan.md "Done" and `status: done` in phase-05-popup-countdown-bar.md. Leave the plan's frontmatter status alone (phase 7 sets it).
5. Remove the worktree and delete the branch. Commit your report on main as its own commit: plans/261201-1100-whats-up-follow-ups/reports/review-<date>-popup-countdown-bar.md.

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
