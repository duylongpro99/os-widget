# Brief: whats-up-redesign-large-widget-fix-cook

You are session "whats-up-redesign-large-widget-fix-cook". Your only job: with /ak-cook, make the large What's up items widget draw on this Mac's desktop, prove it on the installed app, and finish the large-widget acceptance checks, on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-redesign-large-widget-fix-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Main is at 1ebe4f3. `cd apps/macos/OSWidgetKit && swift test` passes 351. The Release build of 040a1ef is installed in /Applications/OSWidget.app and running; one medium and one large items widget are on the desktop (large at about (974,41)).
- Read fully: plans/261130-1152-whats-up-redesign/reports/debug-261201-large-widget-blank.md (cause, candidate lines, the AX check, and where its harness and `large-check.sh` live in its scratchpad under /private/tmp/claude-501/; reuse them if present), reports/acceptance-261130-self-check.md (how the session clicked the medium widget with real CGEvent clicks), docs/setup-guide.md section 1 (install steps), scripts/acceptance-widget.sh, apps/macos/Widget/ItemRow.swift, apps/macos/Widget/ItemsWidgetView.swift.
- Cause (proven): NotificationCenter's renderer computes NaN geometry for the large view ("Invalid view geometry: x is NaN", key-view proxy layout of the Button/Link proxies), so the widget shows only the system background. Small and medium draw. Re-adding the widget does not help. Suspect 1, not yet bisected: the large-only ItemRow, `HStack { kind · Text(ageSince:) }.fixedSize()` at ItemRow.swift:21-29. Next suspects: the row title's `.frame(maxWidth: .infinity)` inside the Link label (ItemRow.swift:20), then the rest of ItemRow and ItemRowActions.
- Operator decision D4 authorizes installing Release builds over /Applications/OSWidget.app, keeping the Keychain token and the App Group data. The supervisor decided that this covers your branch builds for this fix.
- Nothing runs in parallel.

Work
1. Create your own branch and worktree from main (descriptive name with no IDs, e.g. fix/large-widget-blank; worktree outside the main checkout).
2. Make the AX check from the debug report runnable as a script in your scratchpad (not in the repo yet): FAIL when the large What's up widget window has no AXStaticText "What's up" or no AXButton wider than 0, or when NotificationCenter logs "x is NaN" or a new NotificationCenter-*.ips appears after the install. Run it once now on the installed 040a1ef: it must FAIL.
3. Bisect on the real system: change one suspect at a time (start with removing `.fixedSize()` in favour of `.layoutPriority(1)`), build Release, install exactly as setup-guide section 1 says (quit, ditto, `pkill -x OSWidgetWidget || true`, open), reload the widget, run the check. Stop at the smallest change that makes the check PASS. Keep the medium and small widgets drawing the same as before (screenshot them) and keep the large layout as the design has it (age next to the kind, title truncates, ✓ and 🗑 visible).
4. Add the check to the large-widget part of scripts/acceptance-widget.sh as a scripted criterion (clear PASS/FAIL message, no prompt, no server call), `bash -n` it.
5. With the fixed build installed, run the large-widget acceptance by yourself with real clicks, as the self-check did on the medium widget: tap a row (app opens with that item), tap the ✓ (item marked read, app does not open), the large part of `scripts/acceptance-widget.sh 2`, `read` on the large widget's "Đã đọc" pill, and `checklist`. Test items you publish are deleted by the scripts' cleanup; check that 0 are left.
6. Commit each step on the branch (the fix, the script check). Write your report plans/261130-1152-whats-up-redesign/reports/cook-261201-large-widget-fix.md and commit it on the branch.
7. Leave the fixed branch build installed and running, with one app process and one widget extension. Out of scope: other product changes, docs other than your report, the follow-up nits.

Checks
- The AX check FAILs on 040a1ef and PASSes on your build; no new NotificationCenter-*.ips after your last install.
- `cd apps/macos/OSWidgetKit && swift test` passes (≥ 351) on the branch.
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds on the branch.
- Commit messages and changed files contain no plan, phase or decision IDs.

Rules
- Write scope: your branch and worktree (apps/macos/Widget/*, scripts/acceptance-widget.sh, your report); /Applications/OSWidget.app (reinstalls); scratch files outside the repo; server test items that the scripts delete. Do not touch main, docs/, plan or phase files, other reports, the Keychain token, the App Group data, LaunchServices or pluginkit registrations (read-only queries only), network settings, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data when done. Restore any setting and window you move.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, the bisect steps and which change fixed it (file:line), the AX check result before and after, screenshots of small/medium/large by name, the large-widget acceptance results (row tap, ✓ tap, `2` large, `read`, `checklist`), test count, xcodebuild result, what is installed now, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
