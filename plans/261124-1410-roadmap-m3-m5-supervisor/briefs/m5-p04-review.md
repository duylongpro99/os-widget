# Brief: m5-p04-review

You are session "m5-p04-review". Your only job: review branch `usage-report` (phase 4 of the finishing plan: daily
free-plan usage report script and the first reading) with `/ak-code-review`, fix small findings on the branch, mark the
phase as the phase file says, and merge it into main. The supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-04-theo-doi-muc-dung.md, docs/architecture.md §8, and on
  the branch (head 7b250b1, worktree /Users/onedayin20902/personal/os-widget-wt/usage-report) the reports
  plans/261127-2230-m5-hoan-thien/reports/p04-cook.md and usage-week.md and the diff against main.
- State: main at db1ab1a (or later; phase 7 may merge first, disjoint files). The supervisor reran bash -n, shellcheck
  and --self-check on the branch: pass.
- First reading (2026-11-27 UTC): Worker 511 of 100,000 requests, errors 0, exceededCpu 0; DB 2.4% of 500 MB. Verdict
  WARN because CPU fetch p50 18.6 ms / p99 40.2 ms, cron p50 8.2 / p99 21.7 ms, against 2–3 ms p50 measured on
  2026-11-24 (architecture §8).
- Phase 4 stays open after this merge for the daily readings (operator decision D42: daily readings from 2026-11-28;
  the official week is phase 13). Mark it the way the phase file says for "script done, readings running"; if the phase
  file has no such state, mark the script steps checked and leave the status "In progress", and say so.

Work
1. Review the script: correctness of each GraphQL and SQL query against the phase, the verdict thresholds against
   architecture §8, error handling when one source fails, and that no path can print a secret (no set -x, no echo of
   variables holding the token, password or account ID; the header file is 0600 and removed on exit).
2. CPU check, read-only: confirm the unit conversion (Cloudflare cpuTimeP50/P99 are microseconds) with the Cloudflare
   GraphQL schema docs or the field description from an introspection query, and compare with one real request's CPU
   from `scripts/measure-worker.sh` if it reports CPU without writing anything. State in the review report whether
   18.6 ms p50 is real, and whether the Worker free plan's 10 ms CPU limit is at risk (exceededCpu was 0). Do not change
   the Worker; if it looks real, report it as a follow-up.
3. Fix small findings on the branch, each its own commit, rerun the checks.
4. Write plans/261127-2230-m5-hoan-thien/reports/p04-review.md, update the phase status as in Context, commit on the
   branch. Then on main: `git merge --no-ff usage-report`, run `cargo test --workspace` (no Rust change expected) and the
   script's --self-check on main, then remove the worktree and delete the branch.
5. Out of scope: scheduling the daily run, other phases, the Worker, live writes.

Checks
- bash -n, shellcheck and --self-check pass on main after the merge. No process left running.
- grep the merge diff for secrets (sb_secret_, eyJhbGci, postgres:// with a password, Bearer followed by a long token,
  any 32-hex string).
- No plan, phase, milestone or decision IDs in code, comments or commit messages.

Rules
- Write scope: the branch's six files, plan.md and the phase file status, your review report; then the merge commit on
  main. Live: read-only queries only.
- No command may print a secret (operator rule D46): read Keychain values only into a variable inside the command that
  uses them; never `security ... -w` alone, never echo/cat a secret, never set -x; probe secret items to /dev/null.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No GitHub, no push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): findings and fix SHAs, the CPU answer with its
source, the phase-status commit SHA, the merge SHA, checks after the merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
