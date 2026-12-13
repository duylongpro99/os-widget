# Brief: whats-up-follow-ups-p01-review

You are session "whats-up-follow-ups-p01-review". Your only job: review branch feat/whats-up-app-name (phase 1, app file rename, of the What's up follow-ups plan) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark the phase done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md and phase-01-app-file-rename.md, and on the branch the cook report under plans/261201-1100-whats-up-follow-ups/reports/.
- Branch feat/whats-up-app-name, worktree /Users/onedayin20902/personal/os-widget-whats-up-app-name, head 5ea1003 (commits 606301e feat, aa27851 docs, 5ea1003 report). Main passes 351 tests in 31 suites.
- What it changes: the app target gets PRODUCT_NAME "What's up" with module and executable name OSWidget, so the installed file is /Applications/What's up.app with the same bundle ids; new LoginItemMigration (pure decision, 5 tests) and LaunchAtLogin store the path and the user choice and re-register the SMAppService login item once when the bundle path changes; docs/setup-guide.md install block, docs/architecture.md, apps/macos/README.md, scripts/acceptance-widget.sh (app path, preflight fails with the old app or more than one plug-in) and the acceptance-menu-bar.sh warning line follow the new path. The cook installed its build (operator D5 and D4): Login Items in System Settings now shows "What's up"; `sfltool dumpbtm` still lists the record Name as "OSWidget" with the new URL.
- Running in parallel: the phase 5 review (popup files) may merge before you; if main moved, merge anyway (no shared files except plan.md rows).

Work
1. Review `git diff main...feat/whats-up-app-name` for correctness against the phase's requirements and validation.
   - LoginItemMigration and LaunchAtLogin: every path of the decision (first launch, unchanged path, changed path, user turned it off, no stored choice from older builds) does what the phase says; a user who turned launch-at-login off is never turned on again except the documented one-time case for builds that stored no choice, and that case is stated in docs/setup-guide.md.
   - The install block is safe to paste: quoting of the apostrophe path, `|| true` where the old app or the process is absent, the backup step, and the order quit → lsregister -u → remove → copy → pkill widget → open.
   - Supervisor decision: Login Items as the user sees it (System Settings) is the acceptance target; the BTM record Name staying "OSWidget" is accepted and noted, not fixed (resetbtm is forbidden). Update the plan success criterion wording if it still demands the dumpbtm Name, in the same done-mark commit.
   - Run `scripts/acceptance-widget.sh preflight` once against the installed app (no server, no prompt): it must PASS. Do not install, quit or relaunch apps.
2. Fix small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. In the main checkout (/Users/onedayin20902/personal/os-widget, on main; pull nothing) `git merge --no-ff feat/whats-up-app-name` with a conventional merge message. If main moved (another phase merged), merge anyway and resolve conflicts in plan.md by keeping both rows' changes.
4. Mark the phase done on main in one commit: its row in plans/261201-1100-whats-up-follow-ups/plan.md "Done" and `status: done` in phase-01-app-file-rename.md. Leave the plan's frontmatter status alone (phase 7 sets it).
5. Remove the worktree and delete the branch. Commit your report on main as its own commit: plans/261201-1100-whats-up-follow-ups/reports/review-<date>-app-file-rename.md.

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
