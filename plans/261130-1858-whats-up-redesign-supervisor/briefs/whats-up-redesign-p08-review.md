# Brief: whats-up-redesign-p08-review

You are session "whats-up-redesign-p08-review". Your only job: review branch feat/widget-deep-links (phase 8, widget deep links) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 8 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding), phase-08-widget-deep-links.md (untracked in the main checkout; read it there), the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-widget-deep-links.md (on the branch).
- Branch feat/widget-deep-links, worktree /Users/onedayin20902/personal/os-widget-widget-deep-links, head 9120ac0 (commits ad15386, 7b00fab, 9120ac0), based on e4112c7 = current main. Main passes 327 tests; the branch reports 333 (327 + 6).
- Supervisor decisions (2026-11-30 19:56): a deep-link tap follows the operator's expand-to-read rule through `showList(focus:)`; no other read rule. The cook's addition is accepted unless you find a concrete defect: when a tap launches the app before the menu bar exists, the id is kept in `pendingFocus` and applied at the end of `applicationDidFinishLaunching`. Read/delete buttons sit next to the Links, not inside them.
- The user's /Applications/OSWidget.app is running with the same bundle id: do not launch a second copy, do not install over it, and do not run `open "whatsup://..."`. Manual taps move to the final MacBook pass.
- Running in parallel: whats-up-redesign-p06-cook (detail window) on its own branch: App/Detail/*, App/MenuBar/MenuBarController.swift. If main has moved when you merge, just `git merge --no-ff` and resolve.

Work
1. Review `git diff main...feat/widget-deep-links` for correctness: `DeepLink` builds and parses only `whatsup://item/<id>` with safe percent-encoding (round trip for ids with spaces, slashes, unicode), everything else nil; `CFBundleURLTypes` only on the app target, scheme `whatsup`, regenerated Info.plist committed; `application(_:open:)` handles several URLs, ignores non-matching ones, an unknown or deleted id opens the list without focus, and `pendingFocus` cannot fire twice or leak into a later launch; widget hero, "Xem chi tiết" and rows are Links, small and vocab use `widgetURL`, and the read/delete intents are not swallowed by a Link; no identifier changes. Tests are real: mutate the host check and confirm a test fails, then revert.
2. Fix small findings yourself on the branch, each as its own commit with a test where it is behaviour. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Run the checks below on the branch. Then in the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff feat/widget-deep-links` with a conventional merge message.
4. On main mark phase 8 done: its row in plans/261130-1152-whats-up-redesign/plan.md to "Done", and `status: done` in phase-08-widget-deep-links.md (untracked on main; commit it), noting the manual taps moved to the final MacBook pass. Commit that, with your report, as its own commit on main.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: other phases.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch and again on main after the merge: all pass; count ≥ 333 plus whatever else was merged meanwhile.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds; `plutil -p` of the built app lists the `whatsup` scheme.
- `git diff e4112c7 -- apps/macos | grep -E '^[-+].*(PRODUCT_BUNDLE_IDENTIFIER|APP_GROUP|Keychain)'` is empty.
- Commit messages and new files contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md, phase-08-widget-deep-links.md and your report only). Do not touch docs/**, other phase files, /Applications/OSWidget.app, LaunchServices registrations, the Worker, supabase/, crates/, or p06's branch and worktree.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's other untracked files in the main checkout.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-widget-deep-links.md in Vietnamese, committed on main.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings with file:line and the fix commit SHA for each, the mutation check result, the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the clean xcodebuild and plist result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
