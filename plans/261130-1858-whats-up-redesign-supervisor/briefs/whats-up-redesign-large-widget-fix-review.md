# Brief: whats-up-redesign-large-widget-fix-review

You are session "whats-up-redesign-large-widget-fix-review". Your only job: review branch fix/large-widget-blank with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor". Do not mark phase 9 done.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: on the branch, plans/261130-1152-whats-up-redesign/reports/cook-261201-large-widget-fix.md; on main, reports/debug-261201-large-widget-blank.md and reports/acceptance-261130-self-check.md.
- Branch fix/large-widget-blank, worktree /Users/onedayin20902/personal/os-widget-large-widget-fix, head e161651 (commits 00812a0 fix, 55d049d script criterion, e161651 report), based on main 1ebe4f3. Main passes 351 tests.
- What it changes: in apps/macos/Widget/ItemRow.swift the live age text `Text(ageSince:)` sits in a fixed 62 pt frame inside the `.fixedSize()` HStack, because NotificationCenter's renderer measured its ideal width as NaN and left the whole large widget blank; scripts/acceptance-widget.sh gains a `large-draw [SINCE]` criterion (AX check of the large widget window plus no NaN log or new NotificationCenter crash report), also run by `all`.
- The Release build of 00812a0 is installed in /Applications/OSWidget.app and running, and the large widget draws. Do not reinstall unless step 5 says so.
- Nothing runs in parallel.

Work
1. Review `git diff main...fix/large-widget-blank` for correctness:
   - 62 pt fits the longest age the row can show in every unit `WidgetAge.format` allows (seconds, minutes, hours, days, months, years; two-digit values like "59 minutes", "11 months", "23 hours") at 11 pt, in English and Vietnamese locales (measure with an offscreen harness outside the repo; do not commit it). If a value is clipped, choose a width that fits all and say which string set it.
   - The title still truncates and stays readable at the large widget's row width with the ✓ and 🗑 visible (offscreen render, light and dark).
   - The `large-draw` criterion: finds the right window, clear PASS/FAIL message and exit code, no token, no server call, no prompt; `bash -n` passes. Run `scripts/acceptance-widget.sh large-draw` once against the installed build: it must PASS.
2. Also fix on the branch, as its own commit: the `checklist` question in scripts/acceptance-widget.sh that still says a row tap does nothing; the new design opens the app at that item when the row body is tapped (read the widget views and the deep-link handling to word it exactly).
3. Fix other small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
4. In the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff fix/large-widget-blank` with a conventional merge message. Remove the worktree (delete its gitignored build folders, including the cargo `target/`, as part of the removal; if a hook blocks a command that names `target/`, remove the whole worktree directory with `git worktree remove --force`) and delete the branch. Commit your report on main as its own commit.
5. After the merge, `git diff 00812a0 main -- apps/` must be empty unless you changed product code. If it is not empty, install main exactly as docs/setup-guide.md section 1 says and run `scripts/acceptance-widget.sh preflight` and `large-draw` again (both must PASS).

Checks
- `cd apps/macos/OSWidgetKit && swift test` on main after the merge: ≥ 351, all pass.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds; delete the derived data after.
- `scripts/acceptance-widget.sh large-draw` PASS on the installed build at the end; one app process and one widget extension.
- Commit messages contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit, your report on main, and (only per step 5) /Applications/OSWidget.app. Do not touch plan.md or phase files, docs/, other reports, running processes you did not start, the Keychain, the App Group data, the server, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only. Do not commit the operator's other untracked files.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261201-large-widget-fix.md in Vietnamese.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: findings with file:line and fix commit SHAs, the age-width measurement (longest string per locale), the render result, the `large-draw` result, the merge commit SHA, the report commit SHA, test count on main, the xcodebuild result, what is installed, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
