# Brief: whats-up-redesign-p05-review

You are session "whats-up-redesign-p05-review". Your only job: review branch feat/expanded-item-list (phase 5, item list with the newest item expanded) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 5 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding), phase-05-item-list-expanded.md (untracked in the main checkout; read it there), the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-expanded-item-list.md (on the branch). Skim phase-06-detail-window.md and phase-08-widget-deep-links.md (they consume ItemDetailContent, the open-window callback and `showList(focus:)`). Design: plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html (list and expanded card).
- Branch feat/expanded-item-list, worktree /Users/onedayin20902/personal/os-widget-expanded-item-list, head 4463949 (commits c07500d, 2665ebe, 4463949), based on be4b407 = current main. Main passes 312 tests; the branch reports 327 (312 + 15).
- Operator read rule (binding): expanding a collapsed row, opening its link or opening it in the window marks it read through `store.markRead`. The newest item, expanded by default, stays unread until the user marks it or opens its link. Collapsing never changes the read state.
- Supervisor decisions on the cook's deviations (2026-11-30 19:48), accepted unless you find a concrete defect: (1) `focus(id)` on a collapsed item marks it read (it is an expand the user asked for by tapping a widget item); focusing the newest item does not; (2) the 320 pt cap applies only to the newest item (other expanded rows show full content); (3) ⤢, double-click and "Xem tiếp" mark read in the list now, since the window does not exist yet (phase 6 will also mark on show; make sure nothing double-counts or flickers); (4) VStack instead of LazyVStack to measure the popover height (items are few because of TTL; check nothing scales badly with, say, 50 items).
- The user's /Applications/OSWidget.app is running with the same bundle id: do not launch a second copy or install over it. Render views offscreen to PNG with a throwaway harness outside the repo (not committed) when you need to see layout. On-screen checks move to the final MacBook pass.
- Nothing runs in parallel.

Work
1. Review `git diff main...feat/expanded-item-list` for correctness: `ListExpansion` (newest always expanded, toggles, dropped ids, focus, user-expanded change reported) and that the view marks read exactly per the rule above (no mark on open of the list, on collapse, or for the default-expanded newest item); footer actions mark read/unread, open link (marks read), ⤢, delete; height cap 320 pt with fade and "Xem tiếp trong cửa sổ lớn"; double-click on an expanded card outside buttons and links opens the window callback and clicking a link does not trigger it; `showList(focus:)` expands, scrolls and flashes; new items arriving while the list is open keep the existing highlight; popover ~410 pt wide, max 600 pt tall; the icon animator wiring in MenuBarController is intact; expansion state clears when the list closes; palette and light/dark follow ThemeClock. Tests are real: mutate the newest-stays-unread rule and confirm a test fails, then revert.
2. Fix small findings yourself on the branch, each as its own commit with a test where it is behaviour. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Run the checks below on the branch. Then in the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff feat/expanded-item-list` with a conventional merge message.
4. On main mark phase 5 done: its row in plans/261130-1152-whats-up-redesign/plan.md to "Done", and `status: done` in phase-05-item-list-expanded.md (untracked on main; commit it), noting the on-screen checks moved to the final MacBook pass. Commit that, with your report, as its own commit on main.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: the detail window, deep links, docs.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch and again on main after the merge: count ≥ 327, all pass.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds (app and widget).
- Commit messages and new files contain no plan, phase or decision IDs. No throwaway harness is committed.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md, phase-05-item-list-expanded.md and your report only), scratch files outside the repo. Do not touch docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's other untracked files in the main checkout.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-expanded-item-list.md in Vietnamese, committed on main.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings with file:line and the fix commit SHA for each, the mutation check result, what the renders showed (if any), the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the clean xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
