# Brief: m5-p11-acceptance

You are session "m5-p11-acceptance". Your only job: phase 11 of the finishing plan, the acceptance of PRD §10.1–10.6 on
this MacBook with the final app and the real producers, with the operator's eyes and hands relayed by the supervisor.
The supervisor is session "supervisor-project". You do NOT push and you change no code.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-11-nghiem-thu-tren-macbook.md (your spec), reports/
  macbook-install.md (how phase 6 ran the scripts: `acceptance-menu-bar.sh` reads y/n from /dev/tty, so phase 6 ran it
  through a pty wrapper outside the repo; `acceptance-widget.sh` reads from a FIFO via OPERATOR_INPUT; the "y" typed is the
  operator's relayed answer, never your own guess), reports/settings-front-review.md, reports/producer-blog.md, the phase 9
  report(s), docs/setup-guide.md.
- State: main at c1a321a. Installed app = merged main b4eee77 (Settings window fix), installed by the operator at
  13:43:33, PID 93681, one widget. Phases 1–9 and 12 Completed.
- Server: OS_WIDGET_SERVER=https://os-widget.longdaobk17.workers.dev (not a secret). Tokens: Keychain items
  os-widget-publish-token and os-widget-client-token; read each only into a variable inside the command that uses it.
- Producers: Hermes cron job 5a5dd874ca73 writes every ~10 min (outputs ~/.hermes/cron/output/5a5dd874ca73/, read-only for
  you); vocab items come from the vocab cron. Blog repo duylongpro99/cris_blog, workflow notify-os-widget.yml, has a
  manual run (workflow_dispatch) with a test slug (see producer-blog.md for its inputs). Real items are never deleted.
- Operator decisions that hold here: D37 (2026-11-27) no second Mac, "máy khác" = the real producers' machines; D45 numbers
  for the breaker. Requirement 5 of phase 6 (offline status) was accepted by the operator without a real Wi-Fi test; this
  phase's requirement 4 needs Wi-Fi off: ask, and if the operator declines, record "không kiểm được" exactly as the phase
  file's fallback says.
- Hook note: a repo hook blocks shell commands whose text contains a build products path; you should not need any.

How the operator is reached
- You never ask the operator directly and never open a dialog. Send each eye question or hands-on step to
  supervisor-project with SendMessage BEFORE the moment it is needed (popups close after 30 s), as one numbered list per
  batch with the exact thing to look at or click, and your expected answer. The supervisor relays the operator's words
  verbatim; quote them in the report.
- Running the blog workflow (workflow_dispatch) is the operator's hand step (from the GitHub page or phone), unless the
  operator tells the supervisor that you may trigger it with `gh workflow run`; ask in the batch.
- Batch: requirement 1 (+2), then 3, then 4, then 5, then 6.

Work
1. Requirements 1–6 of the phase file in order, capturing log lines with /usr/bin/log (full path, --info) right after each
   step (info lines expire within minutes).
2. Clean up: script items self-delete; delete any blog test item by id with the client token (DELETE /items/{id}); verify no
   `acceptance-*` or `blog:m5-*` item remains (GET /items, print only ids, sources and dedupe keys).
3. Write plans/261127-2230-m5-hoan-thien/reports/acceptance-macbook.md (PASS / FAIL / không kiểm được per row with log
   lines and the operator's words). Mark the phase 11 steps and status in its file and plan.md row 11 (Completed only if
   every row is PASS or an operator-accepted "không kiểm được"). Commit on main, docs only.
4. Any FAIL: stop, report to the supervisor with the log; do not fix code.

Checks
- `git show --stat` of your commit lists only acceptance-macbook.md, the phase 11 file and plan.md.
- No token or Keychain value in any output, report or commit.
- No log stream, pty wrapper or FIFO process left (`pgrep -fl "log stream"`, your wrapper's name).

Rules
- Write scope: those three files on main; your temp files outside the repo. Do not touch apps/**, crates/**, docs/**,
  scripts/**, the Worker, Supabase, ~/.hermes or the blog repo (other than a manual workflow run the operator allows).
- Live: publish and delete only your own test items, by id.
- No command may print a secret (operator rule D46):
  - Read Keychain values only into a variable inside the command that uses them.
  - Never run `security ... -w` alone, never echo or cat a secret, never use set -x.
  - Send probes of secret items to /dev/null.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only (`todo.md` is the operator's). No plan, phase or decision IDs in commit messages. No push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any plans/*-supervisor/)
  or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): one line per requirement with its key log line and
verdict, the operator's words, cleanup result, commit SHA, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
