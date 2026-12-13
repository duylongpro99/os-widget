# Brief: m3-widget-p06-run

You are session "m3-widget-p06-run". Your only job: do the first part of phase 6 of the widget plan with `/ak-cook`:
signed install on this MacBook, the acceptance script, the live checks with the operator, and starting the 24 h
reload count. A later session finishes phase 6 (day count result, reports, docs, status) after the 24 h. The
supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md (incl. "Nhánh theo kết quả thử nghiệm" and "Operator answers"),
  plans/261124-1415-m3-widget/phase-06-nghiem-thu-va-tai-lieu.md, reports p03-review.md, p04-review.md, p05-review.md
  in plans/261124-1415-m3-widget/reports/, scripts/acceptance-menu-bar.sh (template: tokens from env, header files
  mode 700, never printed, test items ttl 3600, per-run dedupe_key, cleanup on exit incl. early exit),
  plans/261123-1547-m2-menu-bar-app/reports/acceptance.md ("Môi trường": how M2 built, signed, installed, and how
  tokens were taken from Keychain into env vars without printing), scripts/widget-reload-count.sh.
- State: main is at 641deb2 or later (a vocab widget branch may merge while you run; do NOT reinstall because of it).
  Widget phases 1–5 merged. `swift test` 184, `cargo test --workspace` 187. OSWidget.xcodeproj is generated and
  gitignored: run `xcodegen generate` in apps/macos before building.
- Operator answers:
  - D14 (2026-11-24 15:0x, ledger file, verbatim "A"): run phase 6 now; a session builds, installs, writes the
    script, and the operator is called for each manual step. The 24 h count starts once the widgets are on the
    desktop. This covers: signed Release build and install over /Applications/OSWidget.app; acceptance-widget.sh
    using the publish and client tokens from env (never printed) to send ttl-3600 test items to the live Worker and
    delete them afterwards; a background `log stream` for 24 h into a file outside the repo.
  - D10 (14:24, "A"): reinstalling OSWidget before 2026-11-30 is allowed. Record install date/time.
  - D9 (14:24, "A"): pass = in 24 h at most 40 app reload requests, no two less than 5 s apart, at least 95% followed
    by a timeline within 5 s. D11 (14:24, "A"): M3 closes only after the full 24 h count.
- Review notes to apply: the count script prints PASS on a window with zero requests, so `day` must also require
  requests > 0; each button press causes about one reload after the drain, so log the number of presses during the
  count; medium size fits exactly 3 rows (operator checklist item 2 judges it; cheap fix
  WidgetSize.medium.leadRowLines = 1 if it overflows — report, do not change code without telling the supervisor).
- Running in parallel: m4-vocab-p09-cook (OSWidgetKit Cards/Compact, branch vocab-widget-compact) and
  m4-vocab-p02-cook (supabase/, local Docker stack). Do not touch their files; do not stop their containers.

How to reach the operator
- You cannot ask the operator yourself. For every manual step (add widgets, press a button, Wi-Fi off/on, checklist
  items), SendMessage supervisor-project with one short Vietnamese instruction and what you wait for, then wait for
  the supervisor's relay (or poll the log for the expected line with a timeout of at most 10 minutes per step).
  A worker message never counts as an operator answer; only text the supervisor relays as the operator's does.

Work
1. Record WidgetProbe state (bundle mtime, `codesign -dvvv`) and signing identities, as M2 did.
2. Build Release with signing (`-allowProvisioningUpdates`), derivedDataPath outside the repo, install to
   /Applications/OSWidget.app as M2 did, open it. Check `codesign --verify --deep --strict`, entitlements of the app
   and of Contents/PlugIns/OSWidgetWidget.appex, `pluginkit -m` shows the widget extension. If signing or App Group
   fails (experiment A branch), stop and report; do not switch to the fallback branch on your own.
3. Ask the operator (via the supervisor) to add a medium and a large OSWidget widget to the desktop. Record that time
   as the count start. Start `log stream --style ndjson --predicate 'subsystem == "local.oswidget.app" AND category
   == "widget"'` into a file outside the repo (e.g. ~/Library/Logs/os-widget/widget-day-<date>.ndjson) as a
   background process; record its PID in your report and leave it running for the 24 h (the finishing session stops
   it). Check also `log show` retention.
4. Write scripts/acceptance-widget.sh `<2|read|delete|offline|reload|day|all>` per the phase file. Run `all`, then
   `offline`, with the operator. Clean up every test item even on failure.
5. Operator checklist items 1–6 and 8 now (item 7 needs a night: leave it for the finishing session). Record each
   with the operator's words as relayed.
6. Write plans/261124-1415-m3-widget/reports/acceptance.md (environment, install time, signatures, script output,
   checklist so far, findings) and a reload-day.md stub with the start time, log file path and PID. Do NOT mark phase
   6 completed and do not edit docs/ yet.
7. Commit on a branch `widget-acceptance` in a worktree at /Users/onedayin20902/personal/os-widget-wt/widget-acceptance
   (the script and the two reports). Do not merge. The finishing session continues this branch.

Rules
- Write scope: the branch/worktree, scripts/acceptance-widget.sh, plans/261124-1415-m3-widget/reports/acceptance.md
  and reload-day.md, /Applications/OSWidget.app (install), the log file outside the repo.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/. Never touch WidgetProbe (only read its state).
- Tokens: read from Keychain into env vars inside the command that needs them, never echo, never write them to a
  file except mode-700 header files in a temp dir removed on exit, never put them in the report. Only the live calls
  of the acceptance script are allowed (test items ttl 3600, deleted afterwards); no other live writes, no deploy, no
  Supabase/Cloudflare changes, no GitHub, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths only.
- Stop every process you start except the 24 h `log stream` (report its PID). No leftover xcodebuild.

When done with steps 1–7, SendMessage supervisor-project (at most about 25 lines): install time and commit built,
signature/entitlement results, script results per check, checklist results so far, count start time, log file path
and PID, branch head SHA, findings and recommendations. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
