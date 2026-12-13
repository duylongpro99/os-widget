# Brief: m5-p04-cook

You are session "m5-p04-cook". Your only job: implement phase 4 of the finishing plan (usage report script and the first
daily reading) with `/ak-cook`, on its own branch and worktree. You do NOT merge. A review session will review and merge
your branch. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-04-theo-doi-muc-dung.md (your spec), docs/architecture.md
  §8 (free-plan limits), scripts/measure-worker.sh and scripts/acceptance-vocab.sh (how secrets are read from Keychain or
  env without echo).
- State: main at 069fd95. cargo 197, swift 194 pass.
- Operator decision D42 (2026-11-27 22:19, verbatim): "A, không có mac mini trong plan nữa nên có thể điều chỉnh tuần
  chính thức": daily background readings from 2026-11-28; the official week starts when the producers are connected.
- The Cloudflare read-only API token does not exist yet; creating it is the operator's step. The supervisor is asking
  the operator for it now. Until it exists, build and test the script against the sample JSON files, run the Supabase
  part live (read-only), and send supervisor-project the exact Keychain service and account names the script reads, so
  the supervisor can tell the operator. When the supervisor tells you the token is in Keychain, run the Cloudflare part.
  If it has not come when everything else is done, report DONE_WITH_CONCERNS and say what is left.
- Running in parallel: m5-p01-cook (apps/macos) and m5-p03-cook (crates/cli, live vocab cleanup). Disjoint files.

Work
1. Branch `usage-report`, worktree under /Users/onedayin20902/personal/os-widget-wt/.
2. scripts/usage-report.sh and scripts/testdata/usage-*.json as the phase says; `bash -n` and `shellcheck` clean; a
   self-check mode against the sample files if the phase asks for one.
3. First reading: Supabase part now (read-only queries), Cloudflare part when the token exists. Record the first row and
   the limits in plans/261127-2230-m5-hoan-thien/reports/usage-week.md, and the daily command.
4. Out of scope: scheduling the daily run (the supervisor does it), other phases, any write to live systems.

Checks
- `bash -n`, `shellcheck` on the script; the sample-file run gives the expected output.
- grep the diff and the report for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token).
- No process left running.

Rules
- Write scope: scripts/usage-report.sh, scripts/testdata/usage-*.json, plans/261127-2230-m5-hoan-thien/reports/usage-week.md
  and p04-cook.md. Live: read-only queries only.
- Not allowed: creating tokens, writing live data, deploys, apps/, crates/, docs/, GitHub, push.
- Secrets come from Keychain or env inside the command that needs them; never echo or write them.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths only.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): branch and head SHA, worktree, the script's checks,
the first reading (numbers against limits), what is left, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
