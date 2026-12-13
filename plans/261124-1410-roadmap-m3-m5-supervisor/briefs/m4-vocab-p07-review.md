# Brief: m4-vocab-p07-review

You are session "m4-vocab-p07-review". Your only job: review branch `vocab-acceptance` (phase 7 of the vocabulary plan:
live deploy, CPU and server acceptance) with `/ak-code-review`, fix small findings on the branch, mark phase 7 done and
merge it into main. The supervisor is session "supervisor-project". You do NOT push and you do NOT touch the live system.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, phase-07-deploy-va-nghiem-thu-server.md, and on branch
  vocab-acceptance (head a5f891f, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-acceptance):
  scripts/acceptance-vocab.sh and plans/261124-1415-m4-vocab/reports/acceptance-server.md.
- State: main at e30d215 (the widget milestone was merged and pushed tonight). Test baseline: cargo 197, swift 188
  (`cargo test --workspace && (cd apps/macos/OSWidgetKit && swift test)`). The branch adds only the script and the report.
- What happened live (reported by three sessions, all verified by the supervisor): G1 migration with backup, G2 Worker
  deploy with cron */5 (version bf216bba), G3 17 sample words + 45 words of "Pride and Prejudice" (62 words now),
  criteria 2, 3, 5 PASS, criterion 4 PASS in both parts (interval 5: gaps 300/301 s; interval 15: gap 899 s, run
  2026-11-27 21:10–21:45 under caffeinate), CPU: cron empty p50 9 ms max 17 ms, sent 9/17 ms, POST /vocab/words p50 7 ms
  max 28 ms, no exceededCpu. Live settings are back at enabled true, interval 60, priority normal, rotate, ttl 86400.
- Operator decision D16 (2026-11-24, "A"): G1–G4 allowed in order. G5 (pg_cron) needs a new question; it was not needed
  because no run exceeded CPU.
- Nothing else runs in parallel.

Work
1. Review the branch diff against main: the script (`bash -n`, `shellcheck`, correctness of the waits, the restore
   trap, no secret echo, wall-clock waits) and the report (claims match the script output it quotes; no tokens, keys or
   connection strings; paths and names checked with `git grep`). Fix small findings on the branch, each its own commit.
   Do not run the script against the live system.
2. In the phase 7 file, tick each todo that the report proves, with the evidence section, and leave unticked with a
   one-line reason any that is not proven (G5 is "not needed: no exceededCpu"). Mark phase 7 Completed in the phase
   file and in plan.md the way phases 2–6 and 8–9 were marked. The architecture §8 CPU numbers belong to phase 10; do
   not edit docs/.
3. Write your review report to plans/261124-1415-m4-vocab/reports/p07-review.md in Vietnamese. Commit on the branch.
4. On main: `git merge --no-ff vocab-acceptance`, run the full test command, then remove the worktree and delete the
   branch.
5. Out of scope: phase 10, docs/, product code, any live call.

Checks
- The test command on main after the merge: cargo ≥ 197 and swift ≥ 188 passed. A flaky test: rerun it alone and report
  it; do not edit it.
- grep the diff for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token) before each commit.
- No plan, phase, milestone or decision IDs in commit messages or code comments.

Rules
- Write scope: the vocab-acceptance worktree and branch (scripts/acceptance-vocab.sh, plans/261124-1415-m4-vocab/**),
  then the merge commit on main. Do not touch: product code, docs/, live data, settings, deploys.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only.
- No GitHub, no push. Stop every process you start.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): findings and fix SHAs, the phase-status commit SHA,
the merge SHA, test counts after the merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
