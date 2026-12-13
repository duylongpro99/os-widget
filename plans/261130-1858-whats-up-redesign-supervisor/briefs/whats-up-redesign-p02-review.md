# Brief: whats-up-redesign-p02-review

You are session "whats-up-redesign-p02-review". Your only job: review branch feat/whats-up-name (phase 2, rebrand to "What's up") with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 2 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md, phase-02-rebrand.md, and the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-rebrand.md (on the branch).
- Branch feat/whats-up-name, worktree /Users/onedayin20902/personal/os-widget-whats-up-name, head 2d20b62 (commits 7e3abeb, 2d20b62). Main is at a4fe15f; `cd apps/macos/OSWidgetKit && swift test` passes 239 tests in 22 suites.
- Operator decisions (plan Decisions, binding): "What's up" everywhere the user sees it; bundle ids `local.oswidget.*`, Keychain service, App Group, entitlements, PRODUCT_NAME, project, targets and the OSWidgetKit module unchanged.
- Supervisor decisions (2026-11-30): the install-over check of the phase (token and widget survive, Login Items name) is moved to the final MacBook pass, so do not install over /Applications/OSWidget.app. Cook's kept hits are accepted: Logger subsystem and Notification names "local.oswidget.app", env var OSWIDGET_DEBUG_ANNOUNCE and its debug sample text, type OSWidgetWidgetBundle, project/target/product/module names. Replacing `CFBundleName $(PRODUCT_NAME)` with "What's up" is intended.
- Running in parallel: whats-up-redesign-p01-cook builds new Theme files on its own branch (feat/theme-palettes or similar); files are disjoint from yours. Whoever merges into main second resolves any conflict; if main moved when you merge, rebase-free: just `git merge --no-ff` and resolve.

Work
1. Review the diff `git diff main...feat/whats-up-name` for correctness: every user-visible string changed (menus, window titles, accessibility labels, empty states, widget configurationDisplayName/description, Info.plists), nothing non-user-facing renamed, and no identifier touched. Look for user-visible "OS Widget"/"OSWidget" that grep missed (e.g. split strings, localized strings, `String(localized:)`, alerts, notifications text).
2. Fix small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. In the worktree run the checks below. Then, in the main checkout (/Users/onedayin20902/personal/os-widget, on main), `git merge --no-ff feat/whats-up-name` with a conventional merge message.
4. On main mark phase 2 done: the phase 2 row in plans/261130-1152-whats-up-redesign/plan.md to "Done" and the status in phase-02-rebrand.md (its frontmatter/status line) to done, with a note that the install-over and Login Items check moves to the final MacBook pass. Commit that on main as its own commit.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: other phases.

Checks
- `grep -rn "OS Widget" apps/macos --include='*.swift' --include='*.yml' --include='*.plist'` returns nothing.
- `cd apps/macos/OSWidgetKit && swift test` passes with count ≥ 239 (run on the branch, and again on main after the merge).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <a scratch dir> build` succeeds after the merge.
- `git diff a4fe15f -- apps/macos | grep -E '^[-+].*(PRODUCT_BUNDLE_IDENTIFIER|APP_GROUP|group\.|Keychain|keychain)'` is empty.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md and phase-02-rebrand.md only), your report. Do not touch docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/, p01's branch or worktree.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's untracked files in the main checkout (.agentkit/, plans/*, todo.md and others already untracked).
- No GitHub, no push. Stop every process you start.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-rebrand.md in Vietnamese, committed on main (it may go in the phase-done commit).

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings and the fix commit SHA for each, the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
