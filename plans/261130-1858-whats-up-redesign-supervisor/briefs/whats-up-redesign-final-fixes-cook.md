# Brief: whats-up-redesign-final-fixes-cook

You are session "whats-up-redesign-final-fixes-cook". Your only job: with /ak-cook, fix the two problems the final MacBook pass of the What's up redesign found, on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-redesign-final-fixes-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: the debug report plans/261130-1152-whats-up-redesign/reports/debug-261130-widget-buttons-and-chips.md (in the main checkout, not committed yet; you commit it on your branch with your fix), the acceptance report plans/261130-1152-whats-up-redesign/reports/acceptance-261130-macbook-pass.md, docs/setup-guide.md section 1, scripts/acceptance-widget.sh, apps/macos/App/MenuBar/ExpandedItemCard.swift.
- State: main is at 0362f1c (6723826 plus the acceptance report). `cd apps/macos/OSWidgetKit && swift test` passes 351 tests in 31 suites. The Release build of 6723826 is installed in /Applications/OSWidget.app and running; leave it alone (a later session reinstalls).
- Root causes (proven by the debug session):
  1. The widget showed the old layout with no "Đã đọc" pill because the widget extension process started on 24/11 kept running the old binary after the app was copied over; the system replaced it at 21:23. The install steps never stop the old extension.
  2. In the expanded newest card, "Mới nhất" is an overlay with padding(12) (ExpandedItemCard.swift:120-122), so its centre sits 4 pt above the "Thông báo"/"Đã đọc" chips in the 26 pt HStack (circle at :87); the collapse button at :124 is off by 2 pt the same way.
- Nothing runs in parallel.

Work
1. Create your own branch and worktree from main 0362f1c (descriptive name with no IDs, e.g. fix/card-chips-and-widget-reinstall; worktree outside the main checkout).
2. Chips: align "Mới nhất" and the collapse button with the chip row (the debug report's suggested change, or put them in the same row if cleaner). Verify with an offscreen render harness outside the repo (ImageRenderer, light and dark, short and long source): centre offset 0 pt after the fix, 4 pt before. Do not commit the harness. Note in the report the long-source age truncation ("8 mi…") the debug saw; fix it only if it is a one-line layout priority change in the same view.
3. Install steps: in docs/setup-guide.md section 1, after the copy into /Applications, stop the old widget extension (`pkill -x OSWidgetWidget || true`) so the new one loads; one sentence on why.
4. scripts/acceptance-widget.sh: update the operator prompts for the Aurora layout (tap the "Đã đọc" pill on the large item at the top; the ✓ exists only on rows of the large widget; remove "3 rows/6 rows" and "no check mark" text, per the debug report's line list), and add a preflight that fails with a clear message when the running OSWidgetWidget process's executable is not the installed file (compare the inode of the running binary, e.g. via `lsof -p <pid>` txt entry, with `stat` of /Applications/OSWidget.app/Contents/PlugIns/…/OSWidgetWidget). `bash -n` the script.
5. Commit the debug report on your branch with the fix.
6. Out of scope: other product changes, reinstalling the app, running acceptance scripts against the live server.

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes (≥ 351).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds.
- `bash -n scripts/acceptance-widget.sh`; run only its new preflight function against the current machine if it can run without the server and without prompting (it should pass now: the running extension is the installed one).
- Commit messages and changed files contain no plan, phase or decision IDs.

Rules
- Write scope: your branch and worktree: apps/macos/App/MenuBar/ExpandedItemCard.swift, docs/setup-guide.md (section 1 only), scripts/acceptance-widget.sh, the debug report, your report. Do not touch main, /Applications/OSWidget.app, running processes you did not start, the server, the Keychain, the App Group data, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.
- Write your report to plans/261130-1152-whats-up-redesign/reports/cook-261130-final-fixes.md in Vietnamese, committed on your branch. Skip the automatic journal.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, the render measurement before/after, the setup-guide and script changes with the preflight result, test count, xcodebuild result, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
