# Brief: m3-widget-p06-finish

You are session "m3-widget-p06-finish". Your only job: finish phase 6 of the widget plan with `/ak-cook`, except
checklist item 7 and the phase status. That means the 24 h reload count result, the reports, and the docs, all on the
existing branch `widget-acceptance`. You do NOT merge and you do NOT mark phase 6 completed: a later review session
judges checklist item 7 after tonight, then merges. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md, phase-06-nghiem-thu-va-tai-lieu.md, reports/acceptance.md and
  reports/reload-day.md on branch widget-acceptance (head c788c56), scripts/acceptance-widget.sh and
  scripts/widget-reload-count.sh on that branch, docs/architecture.md §6 and §9, docs/roadmap.md (Giai đoạn 2
  "Kết quả" is the template for Giai đoạn 3).
- State: main at b44cd2f. Branch widget-acceptance c788c56 has a worktree at
  /Users/onedayin20902/personal/os-widget-wt/widget-acceptance (check `git worktree list`; recreate it from the branch
  if missing). Installed app: /Applications/OSWidget.app built from 641deb2 at 2026-11-24 15:02:17.
- The count window is [2026-11-24 15:28:48, 2026-11-25 15:28:48) +0700. The source is
  ~/Library/Logs/os-widget/widget-day-20261124.ndjson, written by `log stream` PID 6328, which is STILL RUNNING.
  Do NOT stop PID 6328: checklist item 7 (after a night of sleep, the widget shows an item published during the night)
  is judged from this file tomorrow morning, using the vocab cards the live cron starts sending tonight.
- Operator decisions: D9 (2026-11-24 14:24, "A"): pass = in 24 h at most 40 app reload requests, no two less than 5 s
  apart, at least 95% followed by a timeline within 5 s. D11 (14:24, "A"): M3 closes only after the full 24 h count.
- Supervisor decision (2026-11-24 17:26): report two numbers. The first is the acceptance part, from 15:28:48 to the
  end of the offline check at about 17:20; it includes test items published by acceptance-widget.sh, acceptance-menu-bar.sh and
  acceptance-server.sh (15:34:05–15:34:20). The second is real use after it. Judge D9 on the full window as decided,
  and show the acceptance share beside it. If the full window fails D9 only because of the acceptance part, do not
  re-judge it: report the numbers and send the question to the supervisor, who takes it to the operator.
- Running in parallel: m4-vocab-p07-live-2 on branch vocab-acceptance (live vocab ingest, settings tests, its script
  and report). Do not touch its files. It does not edit docs/.

Work
1. In the worktree: cut a copy of the log to the window, in a file outside the repo, by `timestamp`. Run
   `scripts/acceptance-widget.sh day --input <cut file>`. It must also require requests > 0. Record its whole output.
   Count the requests separately for the acceptance part and the real-use part, the button taps, any pair less than 5 s
   apart, the timeline-within-5-s share, the hourly distribution, and the gaps when the machine slept.
2. Fill the "Kết quả" section of plans/261124-1415-m3-widget/reports/reload-day.md with these numbers and the D9
   verdict. Update acceptance.md where the count result belongs. Leave checklist item 7 as "chờ: đêm 26–27/11, thẻ vocab
   từ cron" in both files.
3. Update docs/architecture.md §6 and §9, and the docs/roadmap.md Giai đoạn 3 "Kết quả" section, as the phase file says.
   Use the measured numbers. Check every path and name you write with `git grep`. Put checklist item 7 in as pending,
   in the same words.
4. Check that WidgetProbe has not changed (mtime and `codesign -dvvv` CDHash, as in acceptance.md).
5. Commit on widget-acceptance. Do not merge, do not change the phase status, do not push.

Checks
- `bash -n` and `shellcheck` on any script you touch. You change no product code, so the full test suite is not needed;
  if you change a script, run its own self-check if it has one.
- grep the diff for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token) before each commit.

Rules
- Write scope: the widget-acceptance worktree and branch: plans/261124-1415-m3-widget/reports/*.md, docs/architecture.md,
  docs/roadmap.md, scripts/acceptance-widget.sh (bug fixes only). Do not touch: product code, the installed app, PID 6328,
  live data (no publish, no delete), WidgetProbe.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. Stop every process you start, except that PID 6328 stays running.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): the day output (requests full / acceptance part /
real use, taps, pairs < 5 s, timeline share), the D9 verdict, what changed in docs (sections), WidgetProbe check, branch
head SHA, findings. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
