# Brief: whats-up-follow-ups-p07-verify

You are session "whats-up-follow-ups-p07-verify". Your only job: with /ak-project-management, run phase 7 (on-device verification) of the What's up follow-ups plan on this MacBook by yourself, and mark the plan done when every check passes. You write no product code and no docs. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md (Decisions, Success criteria, Unresolved questions) and phase-07-on-device-verification.md, and the cook and review reports of phases 1 to 6 under plans/261201-1100-whats-up-follow-ups/reports/ (the phase 5 cook report has the CPU baseline and procedure), docs/setup-guide.md section 1, scripts/acceptance-widget.sh, scripts/acceptance-menu-bar.sh.
- Main has phases 1 to 6 merged. `/Applications/What's up.app` is installed from the phase 1 branch (it lacks the phase 5 countdown change), so step 1 reinstalls from main.
- Operator instruction (verbatim, 2026-11-30): "có quá nhiều câu hỏi nhỏ đặt cho tôi trong khi các session có thể tự kiểm tra được, vui chỉ hỏi kiểm tra từ tôi khi cần thiết". Verify everything yourself. Operator decisions: D4 authorizes installing Release builds over the installed app (token and App Group data kept); D5 renamed the app to "What's up.app".
- Supervisor decisions on the plan's questions: (1) for the idle blink you may mark the unread items read, then mark exactly those ids unread again and confirm the unread count matches the start; (2) a leftover "OSWidget" entry in System Settings Login Items may be removed through System Settings AX (never `sfltool resetbtm`); (3) desktop widgets that stop drawing may be removed and re-added in the same size and place. The BTM record Name in `sfltool dumpbtm` staying "OSWidget" is accepted; System Settings is the acceptance target. The offline and attention icon states stay render-verified (no network change, no token change).
- Things earlier phases left for you: phase 3 — check in Monochrome that "Đã đọc" is readable (its label is cut out of a solid pill) and distinct from "Xem chi tiết", and the ✓ is clear; phase 5 — the Release CPU of OSWidget and WindowServer against the baseline (OSWidget 12.49%, WindowServer 32.93%, seconds 5–30, three runs), and the hold-on-hover / resume visual check; phase 6 — criterion 6 asks for the summary in the expanded card or the detail window.
- Nothing runs in parallel.

Work
1. Do the phase's steps 1 to 9 in order, saving evidence (screenshots, recordings, log lines, command output) in a scratch folder outside the repo. Keep any Mac awake while you work (`caffeinate -i -w $$` or similar) and stop it at the end.
2. If a check FAILs, record it with evidence and report it; do not fix product code. If a FAIL is in your own procedure (stale script prompt, timing), say so.
3. Write the report plans/261201-1100-whats-up-follow-ups/reports/verify-<date>-on-device.md: build SHA, install result, a table of every success criterion with PASS/FAIL and evidence file names (do not commit evidence), the CPU numbers per run, what was restored.
4. Step 10: only when every check passed, in one commit with the report: every phase row in plan.md "Done", `status: done` in phase-07, the plan frontmatter `status: done`, and tick the success criteria. Otherwise commit only the report and leave the plan in progress.

Checks
- At the end: `/Applications` has only "What's up.app" of this project; `pgrep -x OSWidget` one process and one widget extension; appearance, widget style, Reduce Motion, quiet mode and read states equal their values before you started; test items deleted; no process of yours left (`pgrep -fl 'acceptance-|screencapture|caffeinate|top -pid'` shows none of yours).

Rules
- Write scope: /Applications/What's up.app (reinstall per D4), the old OSWidget.app if it reappears, desktop widgets you add (remove them at the end), temporary system setting changes that you restore, read states you restore, server test items that the scripts publish and delete, scratch evidence outside the repo, your report and the done-mark lines in plan.md and phase-07. Do not touch product code, docs, scripts, other phase files, the Keychain token, the App Group data, network settings, the Worker, supabase/, crates/.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only. No GitHub, no push.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep going with what is not blocked. Only what a machine truly cannot confirm goes in your report as at most one yes/no question.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: build SHA, install and preflight result, each success criterion with PASS/FAIL, the CPU numbers (OSWidget and WindowServer, per run and mean, against the baseline), every FAIL named with its evidence, what you restored, the commit SHA(s), and whether the plan is marked done. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
