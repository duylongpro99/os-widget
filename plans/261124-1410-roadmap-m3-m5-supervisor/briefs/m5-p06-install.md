# Brief: m5-p06-install

You are session "m5-p06-install". Your only job: phase 6 of the finishing plan. Install the current main build on the
MacBook and check the server-error report, the circuit breaker and the "+N" popup count on the real app, with the
operator's eyes relayed by the supervisor. The supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-06-cai-lai-macbook.md (your spec), reports/a-day-8.md
  (branch "A đạt"), reports/p01-review.md and p07-review.md (status texts, log lines, numbers), apps/macos/README.md,
  scripts/acceptance-menu-bar.sh and scripts/acceptance-widget.sh (what they need and what they clean up).
- State: main at f443b5e. Phase 1, 2 and 7 are merged. Phase 5 chose branch "A đạt" (2026-11-30): install per
  apps/macos/README.md (Release, Personal Team 22LZWPB3XL, -allowProvisioningUpdates, copy to /Applications), no periodic
  rebuild. The running app is /Applications/OSWidget.app (PID 85275, installed 2026-11-27 21:53 from an older main).
- Operator decisions that fix the numbers (verbatim): D43 (2026-11-27 22:19) "A. Chúng ta chúng ta cũng phải support
  circuit breaker vaf rate limit khi server looix"; D45 (2026-11-28) "A" = 5 failed rounds in a row → circuit open; pause
  30 s doubling, at most 15 min, jitter ±20%; 401/403 stop until config changes; 20-request burst then 1 per 6 s.
- Live producers keep publishing while you work (Hermes every 10 min, the blog workflow on new PRs). Their items are real:
  never delete them. Delete only the items your own steps created, by id.

How the operator is reached
- You never ask the operator directly and never open a dialog. Send each eye question or hands-on step to
  supervisor-project with SendMessage BEFORE the moment it is needed (the popup closes after 30 s), in one numbered list
  per batch, each with the exact thing to look at or click. The supervisor relays the operator's words verbatim; quote them
  in the report.
- Steps the operator does by hand: changing the client token or the Worker URL in Settings and setting them back, toggling
  Wi-Fi, clicking "Thử lại ngay". For requirement 3 the operator keeps the real token themselves (not through you).
- Batch the questions: send requirement 3 and 4 together, then 5, then 6 (before you publish), then 7.

Work
1. Install (Requirement 1): build Release from main per apps/macos/README.md, quit the running app cleanly, replace
   /Applications/OSWidget.app, open it. Remove any widget registered from derived data so exactly one widget is registered
   (`pluginkit -m -i local.oswidget.app.widget`). Record commit, install time, codesign summary.
2. Requirement 2: `scripts/acceptance-menu-bar.sh 1` and `scripts/acceptance-widget.sh 2` PASS.
3. Requirements 3 to 7 as the phase file says, with the operator. Capture the log lines (`sync.status`, `sync.circuit`,
   `popup.shown … others=…`) with /usr/bin/log (full path, --info) right after each step; info lines expire within
   minutes. For requirement 7 count requests per minute from the log and show the pause sequence with times.
4. End state: real token and real URL back, `scripts/acceptance-menu-bar.sh 1` PASS again, `GET /items` holds none of
   your test items.
5. Write plans/261127-2230-m5-hoan-thien/reports/macbook-install.md (result per requirement with log lines and the
   operator's words), mark the phase 6 steps and status Completed in the phase file and plan.md. Commit on main, docs only.
6. Do NOT log out and do NOT run checklist 10 of phase 5: logging out closes every terminal session. Tell the supervisor
   when you are done; the supervisor schedules the logout with the operator.

Checks
- `git show --stat` of your commit lists only macbook-install.md, the phase 6 file and plan.md.
- No token, URL secret or Keychain value in any output, report or commit.
- No build or log process left running when you report (`pgrep -fl xcodebuild`, `pgrep -fl "log stream"`).

Rules
- Write scope: those three files on main, /Applications/OSWidget.app, derived data you create. Do not touch docs/**,
  apps/** sources, crates/**, the Worker, settings in Supabase, ~/.hermes or the blog repo.
- Live: publish and delete only your own test items, by id. No other writes.
- No command may print a secret (operator rule D46):
  - Read Keychain values only into a variable inside the command that uses them.
  - Never run `security ... -w` alone, never echo or cat a secret, never use set -x.
  - Send probes of secret items to /dev/null.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No plan, phase or decision IDs in commit messages. No push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any plans/*-supervisor/)
  or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): installed commit and time, widget count, the two
script results, one line per requirement 3 to 7 with its key log line, the end state, the commit SHA, the report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
