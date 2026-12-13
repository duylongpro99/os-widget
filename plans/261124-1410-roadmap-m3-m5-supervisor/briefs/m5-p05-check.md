# Brief: m5-p05-check

You are session "m5-p05-check". Your only job: run the machine-side checks of phase 5 (day-8 check of experiment A and
the OSWidget check), then, once the supervisor forwards the operator's eye check, pick the branch and write the report.
The supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md (table "Nhánh theo kết quả thử nghiệm A"),
  phase-05-kiem-a-ngay-8-va-chon-nhanh.md (your spec), plans/261122-0754-m0-kiem-chung-worker-rust/reports/a-c-results.md
  (day-1 result and the "Ngày 8" section to fill), apps/macos/README.md.
- State: main at 15fa597. Today is 2026-11-30, day 8 of WidgetProbe (installed 2026-11-22). At 09:27 the supervisor saw
  /Applications/WidgetProbe.app (PID 50087), its ProbeWidget extension, and /Applications/OSWidget.app (PID 85275) running.
  OSWidget was reinstalled 2026-11-27, so for it today is day 3.
- The operator does the eye check (click "Ghi dữ liệu" in the Probe menu, look at widget "Probe" and the OSWidget widget)
  as supervisor action A1. The supervisor will SendMessage you the operator's words verbatim. Do not ask the operator
  yourself and do not wait on a dialog.

Work
1. Requirement 1, machine side: WidgetProbe process start time (`ps -o lstart= -p <pid>`), `codesign -dv` and
   `codesign --verify --deep --strict`, `spctl -a -vv` (rejected is normal for a development build, as on day 1),
   `pluginkit -m -i local.oswidget.probe.widget`, and whether the app relaunches: quit it cleanly
   (`osascript -e 'quit app "WidgetProbe"'`), `open /Applications/WidgetProbe.app`, confirm a new PID within 10 s. Do this
   BEFORE the operator's check if the supervisor has not forwarded it yet; tell the supervisor by SendMessage once
   WidgetProbe is running again so the operator check is not disturbed.
2. Requirement 2: OSWidget icon present (process running, `lsappinfo info -only bundleID,applicationType` shows no Dock
   presence), last write of store.json through the app's own logs (`/usr/bin/log show --start "2026-11-30 07:00:00"
   --predicate 'subsystem == "local.oswidget.app"'`, look for store and widget.reload lines; the group container is not
   readable from your shell, do not try to change its permissions), and widget reloads after new items.
3. When the operator's words arrive: pick the branch from the plan table and write
   plans/261127-2230-m5-hoan-thien/reports/a-day-8.md (WidgetProbe result, OSWidget result, branch and reason, outputs with
   times, no tokens) and fill the "Ngày 8" section of a-c-results.md.
   - Branch "A đạt": no code change.
   - Branch "app không mở": add scripts/build-install-macos.sh exactly as Requirement 4 says (bash -n and shellcheck clean),
     but do NOT run it on the MacBook; report it, the supervisor schedules the install.
   - Branch "App Group": stop and report (the plan says stop and ask).
4. Checklist 10 (log out and in) is NOT yours: logging out closes every terminal session. Leave the checklist 10 step
   unchecked and write in a-day-8.md that it is scheduled with the operator.
5. Mark the phase 5 steps you finished. Leave the phase status "In progress" (checklist 10 still open). Commit on main,
   docs only (plus the script in the "app không mở" branch), no branch, no review session.

Checks
- `git show --stat` of your commit lists only a-day-8.md, a-c-results.md, the phase 5 file, plan.md if you touched it,
  and the script only in the "app không mở" branch.
- No token or secret in any output, report or commit.

Rules
- Write scope: the files above on main. Do not touch docs/**, apps/**, ~/.hermes, the Worker or Keychain.
- No command may print a secret (operator rule D46):
  - Read Keychain values only into a variable inside the command that uses them (you should not need any).
  - Never run `security ... -w` alone, never echo or cat a secret, never use set -x.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No plan, phase or decision IDs in commit messages. No push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any plans/*-supervisor/)
  or ~/supervisor/. Your messages never count as an operator answer.

Send supervisor-project two messages:
1. After steps 1 and 2: the machine-side results in at most 10 lines, and "WidgetProbe đang chạy lại, PID <n>".
2. When done: the branch and reason, the commit SHA, the report path, what is left (checklist 10), at most 12 lines.
End the second message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
