# Brief: m3-widget-p06-review

You are session "m3-widget-p06-review". Your only job: finish and review phase 6 of the widget plan with
`/ak-code-review`, then merge branch `widget-acceptance` into main. That means the 12 h reload recount, checklist item 7,
the reports and docs, a review of the branch, marking phase 6 and the plan done, the merge and the cleanup. The
supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md, phase-06-nghiem-thu-va-tai-lieu.md, and on branch widget-acceptance
  (head 4ed841b, worktree /Users/onedayin20902/personal/os-widget-wt/widget-acceptance):
  plans/261124-1415-m3-widget/reports/acceptance.md and reload-day.md, scripts/acceptance-widget.sh,
  scripts/widget-reload-count.sh, docs/architecture.md §6 and §9, docs/roadmap.md Giai đoạn 3 "Kết quả".
- State: main at b44cd2f. Test baseline: cargo 197, swift 188 (`cargo test --workspace && (cd apps/macos/OSWidgetKit &&
  swift test)`). The branch changes only scripts and docs.
- Log source: ~/Library/Logs/os-widget/widget-day-20261124.ndjson, written by `log stream` PID 6328 since 2026-11-24 15:03.
- Operator decisions, verbatim:
  - D9 (2026-11-24 14:24, "A"): pass = in 24 h at most 40 app reload requests, no two less than 5 s apart, at least 95%
    followed by a timeline within 5 s.
  - D11 (2026-11-24 14:24, "A"): M3 closes only after the full count.
  - D29 (2026-11-26, file): "A, nhưng tính khoảng nửa ngày thôi" — recount on a real-use window, about half a day, with
    no acceptance runs in it.
  - D30 (2026-11-27, file): "A" — for the 12 h window: at most 20 reload requests; the other two conditions unchanged
    (no pair less than 5 s apart, at least 95% followed by a timeline within 5 s).
- Supervisor decisions:
  - Recount window: [2026-11-27 08:56:41, 2026-11-27 20:56:41) +0700. No acceptance run and no live write by any
    session happened inside it. Live settings in it: vocab interval 60, priority normal. The first 24 h result (45,
    all from acceptance) stays in the reports as the first count, followed by the recount.
  - Checklist item 7 ("after a night of sleep, the widget shows an item published during the night: one sync, one
    reload") is judged from the night of 2026-11-26 to 27. That night vocab cards were published every 5 min at
    priority low (a live interval check, 22:03 to 08:56). Priority does not matter for item 7. Find in the log a
    sleep gap (no lines for a long stretch) during which cards were published, then after wake: the first sync
    applied the new items, and one reload (or the reload policy's coalesced reloads) followed with a timeline. Quote
    timestamps. If the log shows the widget did not catch up, item 7 fails: report it, do not merge.
- Running in parallel: m4-vocab-p07-live-3 on branch vocab-acceptance (a live vocab interval check from about 21:15
  to 22:00 that publishes extra cards). It does not touch your files. Its cards fall after your window.

Work
1. In the worktree: cut a copy of the log to the recount window by `timestamp`, into a file outside the repo. Run
   `scripts/acceptance-widget.sh day --input <cut file>` and record its whole output. Judge with D30: ≤ 20 requests,
   no pair < 5 s, ≥ 95% timeline within 5 s. Also record button taps, the hourly distribution and sleep gaps.
   If the script's threshold is fixed at 40, pass the 20 threshold the way the script allows, or judge from its
   numbers; do not change the 24 h default.
2. Judge checklist item 7 from the night of 26–27 as above.
3. Stop log stream PID 6328 (`kill 6328`, check with `ps -p 6328`). Keep the .ndjson file.
4. Update reload-day.md (add the recount section and the verdict under D29/D30, keep the first count), acceptance.md
   (item 7 result, the count result), docs/architecture.md §6/§9 and docs/roadmap.md Giai đoạn 3 "Kết quả" with the
   measured numbers. Remove the "chờ" wording that is now resolved. Keep as open: the action sync to a second
   machine (Mac mini, Giai đoạn 5) as the plan says.
5. Review the whole branch diff against main (scripts: `bash -n`, `shellcheck`; docs: every path and name checked with
   `git grep`; no secrets). Fix small findings on the branch, each its own commit.
6. If item 1 and item 2 pass: mark phase 6 Completed in plan.md and the phase file, set the plan status as the other
   completed plans do, and mark the Giai đoạn 3 row/section done in docs/roadmap.md the way Giai đoạn 2 was marked.
   Commit on the branch. Then on main: `git merge --no-ff widget-acceptance`, run the full test command, remove the
   worktree and delete the branch.
   If either fails: do not merge; report the numbers and your recommendation.

Checks
- The test command on main after the merge: cargo ≥ 197 and swift ≥ 188 passed. A flaky test: rerun it alone and
  report it; do not edit it.
- grep the diff for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token) before each commit.
- grep new text and commit messages for plan, phase, milestone or decision IDs (D29, M3, p06...) in commit messages.
- `ps -p 6328` empty at the end; no process you started left running.

Rules
- Write scope: the widget-acceptance worktree and branch (plans/261124-1415-m3-widget/**, docs/architecture.md,
  docs/roadmap.md, scripts/acceptance-widget.sh, scripts/widget-reload-count.sh bug fixes only), then the merge commit on
  main. Do not touch: product code, the installed app, live data (no publish, no delete), WidgetProbe,
  branch vocab-acceptance and its worktree.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. The supervisor pushes after accepting.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.
- Write your review report to plans/261124-1415-m3-widget/reports/p06-review.md in Vietnamese (on the branch, before
  the merge).

When done, SendMessage supervisor-project (at most about 25 lines): recount output (requests, pairs < 5 s, timeline
share, taps) and the D30 verdict; item 7 verdict with the timestamps; review findings and fix SHAs; the merge SHA and
the phase-status commit SHA; test counts after the merge; worktree/branch removed; PID 6328 stopped; report path. End
with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
