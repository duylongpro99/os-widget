# Brief: whats-up-redesign-p06-review

You are session "whats-up-redesign-p06-review". Your only job: review branch feat/detail-window (phase 6, detail window) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 6 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding), phase-06-detail-window.md (untracked in the main checkout; read it there), the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-detail-window.md (on the branch), and the phase 5 review report plans/261130-1152-whats-up-redesign/reports/review-261130-expanded-item-list.md. Design: plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html (detail window).
- Branch feat/detail-window, worktree /Users/onedayin20902/personal/os-widget-detail-window, head e36c696 (commits c2517b6, e36c696), based on e4112c7. Main has moved: the widget deep links merged (69fae8c, touching AppDelegate, project.yml, widget views, DeepLink). `git merge-tree` shows a clean merge. The branch reports 344 tests (327 + 17).
- Operator read rule (binding): showing an item in the window marks it read; `ItemStore.markRead` does not skip read items, so every path must check `isRead == false` first.
- Supervisor decisions on the cook's deviations (2026-11-30 20:0x), accepted unless you find a concrete defect: `textScale` parameter (default 1) on ItemDetailContent; an expired item is replaced only when the store changes (the store has no expiry timer; same as the list).
- The user's /Applications/OSWidget.app is running with the same bundle id: do not launch a second copy or install over it. Render offscreen with NSHostingView in a throwaway harness outside the repo if you need to see layout. On-screen checks move to the final MacBook pass.
- Nothing else runs in parallel except possibly the deep-link review finishing its report.

Work
1. Review `git diff main...feat/detail-window` for correctness: one reusable window titled "What's up", ~900 × 620, frame autosave name set, opening closes the popover and activates the app; NavigationSplitView sidebar with unread bold, detail with ItemDetailContent larger type and Aurora band, the list's footer actions; previous/next toolbar, ↑/↓ (check plain-key shortcuts do not break typing or scrolling in the sidebar), Esc closes; `DetailSelection` neighbour choice on delete/expiry and empty state; read marking on every path with the isRead check and no duplicates with the list's own marking on ⤢/double-click/"Xem tiếp"; window and observers released or reused correctly (no retain cycle between controller, window and store); palette and appearance via ThemeClock. Tests are real: mutate the neighbour rule and confirm a test fails, then revert.
2. Fix small findings yourself on the branch, each as its own commit with a test where it is behaviour. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Run the checks below on the branch. Then in the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff feat/detail-window` with a conventional merge message; resolve any conflict.
4. On main mark phase 6 done: its row in plans/261130-1152-whats-up-redesign/plan.md to "Done", and `status: done` in phase-06-detail-window.md (untracked on main; commit it), noting the on-screen checks moved to the final MacBook pass. Commit that, with your report, as its own commit on main.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: other phases.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch and again on main after the merge: all pass; on main the count is ≥ 344 + the deep-link tests merged meanwhile.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds (app and widget).
- Commit messages and new files contain no plan, phase or decision IDs. No throwaway harness is committed.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md, phase-06-detail-window.md and your report only), scratch files outside the repo. Do not touch docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's other untracked files in the main checkout.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-detail-window.md in Vietnamese, committed on main.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings with file:line and the fix commit SHA for each, the mutation check result, the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the clean xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
