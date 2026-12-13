# Brief: whats-up-redesign-p07-review

You are session "whats-up-redesign-p07-review". Your only job: review branch feat/aurora-widgets (phase 7, Aurora widgets and the new vocab widget) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, mark phase 7 done, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding), phase-07-aurora-widgets.md (untracked in the main checkout; read it there), the cook report plans/261130-1152-whats-up-redesign/reports/cook-261130-aurora-widgets.md (on the branch). Design: plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html (Aurora widgets section). Skim phase-08-widget-deep-links.md: the next phase wraps the hero and rows in `Link` and uses `widgetURL`, so the view structure should allow that.
- Branch feat/aurora-widgets, worktree /Users/onedayin20902/personal/os-widget-aurora-widgets, head a5f5c15 (commits 074d678, 538e5b3, a5f5c15), based on a6df47d. Main is at 9098aa3 (phase 4 popup merged since) and passes 268 tests; the branch reports 269 (258 + 11). `git merge-tree` shows it merges cleanly.
- Supervisor decisions on the cook's deviations (2026-11-30 19:30), accepted unless you find a concrete defect: (1) a delete button in the hero's button row and read/delete buttons on the dimmed rows, to keep the intents; (2) "Xem chi tiết" is a label until the deep-link phase; (3) `WidgetSize.small` added, old rowLimit kept because CompactCardTests check those numbers; (4) views split into …View and …Content (taking WidgetSize) for rendering; (5) contentMarginsDisabled with a 14 pt inset so Peek touches the bottom edge on small.
- Cook concern, decided by the supervisor: relative times show as "5 phút, 0 giây" because of `Text(date, style: .relative)`; the approved demo shows one unit ("43 phút"). Fix it on the branch if a live-updating single-unit format exists on macOS 26 (for example `Text(.currentDate, format: .reference(to: date, allowedFields: [.year, .month, .day, .hour, .minute], maxFieldCount: 1))` or equivalent); it must keep updating without extra timeline entries or reloads. If no such API compiles, leave it and say so in the report.
- Manual checks that need the installed app (desktop widgets, light/dark/dimmed/accented, slot change, widget-reload-count with the installed build) move to the final MacBook pass; do not install over /Applications/OSWidget.app.
- Running in parallel: whats-up-redesign-p03-cook (menu bar icon: OSWidgetKit/MenuBar/*, App/MenuBar/*) on its own branch. If main has moved when you merge, just `git merge --no-ff` and resolve.

Work
1. Review `git diff main...feat/aurora-widgets` for correctness: `WidgetSnapshot` stays backward compatible (an old snapshot JSON decodes, `latestVocab` nil) and the app writes `latestVocab` even when the vocab item is not among the newest six; timeline entries (now, expiries before the next change, `nextChange`) with policy `.atEnd`, the palette taken from the entry date, no app-side reloads for palette changes; the reload count stays within the phase's limit (≤ 5 extra reloads per day from palette changes; reason it out from the timeline code); dimmed/accented rendering has no mesh, readable ink, `widgetAccentable` on the count, unread dots and Peek; read and delete intents still work; empty and not-yet-synced states use the new name; small and medium vocab only. Tests are real: mutate the old-snapshot decode or the nextChange entry and confirm a test fails, then revert.
2. Fix small findings yourself on the branch, each as its own commit with a test where it is behaviour, including the relative-time fix above. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Run the checks below on the branch. Then in the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff feat/aurora-widgets` with a conventional merge message.
4. On main mark phase 7 done: its row in plans/261130-1152-whats-up-redesign/plan.md to "Done", and `status: done` in phase-07-aurora-widgets.md (untracked on main; commit it), noting the manual checks moved to the final MacBook pass. Commit that, with your report, as its own commit on main.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: other phases, deep links.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch and again on main after the merge: all pass; on main the count is ≥ 268 + the branch's new tests.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds (app and widget).
- Commit messages and new files contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit and the phase-done commit on main (plan.md, phase-07-aurora-widgets.md and your report only). Do not touch docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/, or p03's branch and worktree.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commit messages or branch names. `git add` explicit paths only. Do not commit the operator's other untracked files in the main checkout.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-aurora-widgets.md in Vietnamese, committed on main.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: findings with file:line and the fix commit SHA for each, the relative-time outcome, the mutation check result, the merge commit SHA, the phase-done commit SHA, test counts on the branch and on main, the clean xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
