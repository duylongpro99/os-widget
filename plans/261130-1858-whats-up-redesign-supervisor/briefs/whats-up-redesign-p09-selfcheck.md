# Brief: whats-up-redesign-p09-selfcheck

You are session "whats-up-redesign-p09-selfcheck". Your only job: finish the end-to-end verification of the What's up redesign on this MacBook by yourself, with /ak-project-management: reinstall the Release build of current main over the installed app, run the acceptance scripts, and verify every remaining checklist item with your own evidence (screenshots, logs, offscreen renders, scripted system toggles). You write no product code and no docs. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Operator instruction (chat, 2026-11-30 21:2x, verbatim): "có quá nhiều câu hỏi nhỏ đặt cho tôi trong khi các session có thể tự kiểm tra được, vui chỉ hỏi kiểm tra từ tôi khi cần thiết". So: do not ask the operator anything during the run. Collect only what a machine truly cannot confirm, and send it to the supervisor at the end as at most one or two short yes/no questions (the supervisor relays them).
- Operator decision D4 (verbatim "A"): installing the new Release build over /Applications/OSWidget.app is authorized (keep the Keychain token and App Group data).
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Success Criteria), phase-09-verification-and-docs.md, the earlier pass plans/261130-1152-whats-up-redesign/reports/acceptance-261130-macbook-pass.md (what already PASSED: Peek new 3 waves, popup greeting/focus, hover stops countdown, newest expanded+unread, long item cap, expanding a row marks read + badge, unknown deep link opens list only, single process; what FAILED and is now fixed: widget read button (stale extension), chip alignment), review-261130-final-fixes.md, docs/setup-guide.md section 1 (install commands, now with `pkill -x OSWidgetWidget`), scripts/acceptance-widget.sh, scripts/acceptance-menu-bar.sh.
- State: main is at 040a1ef; `swift test` passes 351. Previous backup of the pre-redesign app is in a scratchpad under /private/tmp (see the acceptance report); keep it.

Work
1. Preflight: `swift test` on main; `git status` shows no tracked change.
2. Install from main exactly as docs/setup-guide.md section 1 says (Release build, quit, ditto, pkill the widget extension, open). Then `scripts/acceptance-widget.sh preflight` must PASS, the app must sync without asking for the token (log or the list), and the installed Info.plist must show CFBundleName "What's up".
3. Scripts: run scripts/acceptance-menu-bar.sh (it needs a TTY: run it under `script -q /dev/null ...` or similar) and the scripted, non-tap criteria of scripts/acceptance-widget.sh; for criteria that wait for a human tap, see step 5. Test items published to the server must be deleted at the end, as the scripts do.
4. Verify by yourself, with evidence saved in a scratch folder outside the repo (screenshots via `screencapture`, window captures via `screencapture -l <windowid>`, log lines via `log show --predicate 'subsystem == "local.oswidget.app"'`, offscreen renders where the screen cannot show it):
   - Menu bar icon: each of the six states at rest (drive states with real conditions you can create and undo safely: publish a test item → new then unread; quiet mode on/off through the app's own setting or defaults key if the code reads one; offline by blocking only the app's server host is NOT allowed — instead use the app's existing debug/offline path if any, otherwise mark offline "render only" and use an offscreen render of the rest pose; attention: render only, do not touch the token).
   - Reduce Motion: toggle it by command (`defaults write com.apple.universalaccess reduceMotion -bool true` or the System Events equivalent), confirm no animation frames in the icon over a state change (capture a short burst of screenshots), then restore the original value.
   - Light and dark: toggle with `osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to ...'`, capture popup, list, detail window and widgets in both, then restore the original mode.
   - Palette: the colours match `PaletteSchedule` for the current time (compare the screenshot's band hue with the expected palette).
   - List: newest card chips aligned; mark read/unread updates badge and widget; detail window opens from ⤢ / double-click / "Xem tiếp" (drive clicks with `osascript` System Events where possible), previous/next and ↑/↓, Esc closes, frame remembered after relaunch and centred on first open (delete the autosaved frame key only if you restore it afterwards), delete the shown test item → neighbour.
   - Widgets: capture the desktop widgets (hide or move other windows with System Events so they are visible, restore afterwards): items small/medium/large and vocab small/medium as present on the desktop, the "Đã đọc" pill and ✓ visible, dimmed/accented rendering via offscreen render if the desktop cannot be switched.
   - Widget taps and deep links: try to click the widget's "Đã đọc" pill and a row via System Events/accessibility; if the widget does not expose clickable elements to automation, use `open "whatsup://item/<test id>"` to verify the app side (list opens with that item expanded and flashed) and record the physical tap as "needs operator".
   - CPU: `top -pid <pid> -l 5` after a state change and while a popup shows; idle within 2 s after the icon animation.
   - Follow-ups to judge: Login Items name (sfltool dumpbtm showed "OSWidget"), popup countdown CPU, vocab widget Peek pose, offline arc clipping (render), list relative times in English on this Mac, previous newest item collapsing when a new item arrives while the list is open.
5. Put everything a machine could not confirm in one short list for the operator (at most two yes/no questions, e.g. "Bấm pill 'Đã đọc' trên widget lớn: mục mờ đi và app không mở?").
6. Restore the machine: appearance mode, Reduce Motion, quiet mode, window positions you moved, any defaults keys you changed; delete server test items; leave exactly one app process. Never print the token.
7. Write the report plans/261130-1152-whats-up-redesign/reports/acceptance-261130-self-check.md: build SHA, install result, script results, a table of every checklist item with PASS / FAIL / needs operator and the evidence file names (do not commit screenshots), follow-up verdicts, and what was restored. Commit only that report on main.

Checks
- `scripts/acceptance-widget.sh preflight` PASS after the install.
- At the end: `pgrep -fl OSWidget` shows exactly one app process plus at most one widget extension; appearance mode and Reduce Motion equal their values before you started; no process of yours is left (`pgrep -fl 'acceptance-|screencapture|top -pid'` empty).

Rules
- Write scope: /Applications/OSWidget.app (reinstall per D4), scratch evidence outside the repo, temporary system setting changes that you restore, server test items that you delete, your report on main. Do not touch product code, docs, plan or phase files, scripts, the Keychain token, the App Group data, network settings, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` the report path only.
- No GitHub, no push.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions or blockers to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep going with what is not blocked. A product defect you find: record it with evidence and report it; do not fix it.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: build SHA, install and preflight result, each script result, counts of PASS / FAIL / needs operator with every FAIL and every "needs operator" item named, the one or two operator questions, follow-up verdicts, what you restored, the report commit SHA. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
