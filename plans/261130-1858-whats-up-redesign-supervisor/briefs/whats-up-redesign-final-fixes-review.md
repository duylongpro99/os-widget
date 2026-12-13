# Brief: whats-up-redesign-final-fixes-review

You are session "whats-up-redesign-final-fixes-review". Your only job: review branch fix/card-chips-and-widget-reinstall with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff` locally, remove the worktree and branch, and report. The supervisor is session "whats-up-redesign-supervisor". Do not mark phase 9 done (a later session does that after the final self-check).

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: on the branch, plans/261130-1152-whats-up-redesign/reports/debug-261130-widget-buttons-and-chips.md and cook-261130-final-fixes.md; plans/261130-1152-whats-up-redesign/reports/acceptance-261130-macbook-pass.md on main.
- Branch fix/card-chips-and-widget-reinstall, worktree /Users/onedayin20902/personal/os-widget-final-fixes, head 1971767 (commits 8ff0092, 661c060, 1cc303c, 1971767), based on 0362f1c = current main. Main passes 351 tests.
- What it fixes: the "Mới nhất" badge and collapse button aligned with the chip row in ExpandedItemCard (4 pt → 0 pt), a one-line `layoutPriority(1)` so the age is not truncated with a long source; docs/setup-guide.md section 1 stops the old widget extension after the copy (`pkill -x OSWidgetWidget || true`); scripts/acceptance-widget.sh prompts for the Aurora layout and a `preflight` that fails when the running widget extension is not the installed binary.
- The Release build of 6723826 is installed and running; leave it, the server, the Keychain and the App Group alone. Do not run acceptance criteria that publish to the server.
- Nothing runs in parallel.

Work
1. Review `git diff main...feat` (the branch) for correctness: the alignment change keeps the badge and collapse button where the design puts them and does not clip the title; check with an offscreen render harness outside the repo (light and dark, short and long source) and do not commit it; the layoutPriority change does not hide the source entirely on short widths; the setup-guide step is correct for this repo's install path and safe when no extension runs; the script preflight finds the right process and binary (handle zero or several OSWidgetWidget processes; clear message; exit code), `bash -n` passes, and the prompt text matches the Aurora widgets (read the widget views). Run `scripts/acceptance-widget.sh preflight` once (it must not touch the server or prompt).
2. Fix small findings yourself on the branch, each as its own commit. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. In the main checkout (/Users/onedayin20902/personal/os-widget, on main) `git merge --no-ff fix/card-chips-and-widget-reinstall` with a conventional merge message.
4. Remove the worktree and delete the branch. Commit your report on main as its own commit.

Checks
- `cd apps/macos/OSWidgetKit && swift test` on main after the merge: ≥ 351, all pass.
- After the merge, on main: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <fresh scratch dir> build` succeeds.
- Commit messages contain no plan, phase or decision IDs.

Rules
- Write scope: the branch and its worktree, the merge commit, your report on main. Do not touch plan.md or phase files, other docs, /Applications/OSWidget.app, running processes you did not start, the server, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only. Do not commit the operator's other untracked files.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/review-261130-final-fixes.md in Vietnamese.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: findings with file:line and fix commit SHAs, the render result, the preflight result, the merge commit SHA, the report commit SHA, test count on main, the xcodebuild result, that the worktree and branch are removed, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
