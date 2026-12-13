# Brief: settings-front-fixes-cook

You are session "settings-front-fixes-cook". Your only job: make the OSWidget Settings window come to the front when the
user opens it, on a branch, with tests, and report. You do NOT merge and do NOT push; a review session merges.
The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Operator decision D51 (2026-11-30 13:4x, verbatim): "A" = fix it now, before the acceptance phase, then reinstall.
- What the operator saw on the installed app (2026-11-30 ~11:09, verbatim): "khi mở cài đặt, panel không nổi lên trên
  cùng, và sau khi lưu, nó không tự tắt". The second half is by design (SettingsModel.save() shows "Đã lưu." and keeps the
  window open): do NOT change it.
- Code: apps/macos/App/Settings/SettingsWindow.swift. show() calls `NSApp.activate()` then
  `window.makeKeyAndOrderFront(nil)` (lines 28-29); the comment on line 5 says it activates on purpose. The app is a
  menu-bar app with no Dock icon (find how: LSUIElement in the Info.plist/project.yml or setActivationPolicy). It is opened
  from the status item menu ("Cài đặt…") and from the error menu item "Mở Cài đặt…".
- Untested hypothesis from the phase 6 session: macOS 14+ cooperative activation; `NSApp.activate()` (no args) may be
  refused while another app is frontmost, and an accessory/UIElement app opened from a menu may need
  `NSApp.activate(ignoringOtherApps: true)` (deprecated but working), `orderFrontRegardless()`, or a window level change.
  This is a guess: prove the cause first.
- Read: apps/macos/README.md (build and install), plans/261127-2230-m5-hoan-thien/reports/macbook-install.md section
  "Quan sát", and how the popup avoids activation (it must keep NOT activating the app).

Work
1. Create your own branch and worktree (descriptive name, e.g. fix/settings-window-front, no IDs).
2. Diagnose: reproduce on this Mac with a debug build run from your worktree (quit the installed /Applications/OSWidget.app
   first with `osascript -e 'quit app "OSWidget"'` and reopen it with `open /Applications/OSWidget.app` when you are done; do
   not leave two copies running). Open Settings from the menu while another app (e.g. Terminal) is frontmost and check
   whether the window is frontmost and key, using a log line you add or AppleScript/`lsappinfo front`. Record what you saw.
3. Fix with the smallest change that brings the window to the front and makes it key every time it is opened (first open,
   reopen after close, reopen while already open but behind other windows). Keep the popup non-activating. Keep the
   "Đã lưu." behavior.
4. Tests: add or extend unit tests where the logic is testable in OSWidgetKit; for the AppKit part, an automated check if one
   is practical, otherwise describe the manual check you ran with its result. Run
   `cargo test --workspace && (cd apps/macos/OSWidgetKit && swift test)` (baseline: cargo 206, swift 206) and a Release build
   of the app per apps/macos/README.md, both from your worktree.
5. Commit on your branch. Do not install into /Applications (the supervisor schedules the install after review).

Checks
- The diff touches only apps/macos/** source and tests (no docs, no Worker, no crates/**).
- Tests pass at or above baseline; Release build succeeds.
- No build, run or log process left running when you report (`pgrep -fl xcodebuild`, `pgrep -fl "log stream"`, and only
  the /Applications copy of OSWidget running).

Rules
- Write scope: your branch and worktree, derived data you create. Do not touch main, docs/**, plans/**, the Worker,
  Supabase, Keychain items, ~/.hermes or the blog repo. Another session is editing docs and apps/macos/README.md on main
  right now: do not touch README.md.
- No command may print a secret (operator rule D46):
  - Read Keychain values only into a variable inside the command that uses them (you should not need any).
  - Never run `security ... -w` alone, never echo or cat a secret, never use set -x.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No plan, phase or decision IDs in code comments or commit messages.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any plans/*-supervisor/)
  or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 15 lines): the proven cause with the evidence, the change
(file:line), branch name, worktree path, commit SHA, test counts, Release build result, the manual check and its result.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
