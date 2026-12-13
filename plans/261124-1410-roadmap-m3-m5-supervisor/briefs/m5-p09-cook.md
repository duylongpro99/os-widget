# Brief: m5-p09-cook

You are session "m5-p09-cook". Your only job right now: prepare phase 9 of the finishing plan (Hermes sends to the
widget, and confirm the vocab producer) up to the operator approval. You find the hook point in Hermes, write the
proposal, and confirm vocab_tick is sending. You do NOT change anything in ~/.hermes; that is the operator's step after
approval. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-09-tich-hop-hermes-va-tu-vung.md (your spec), docs/prd.md
  §5 (producers S2, S3), the CLI `os-widget publish` usage (crates/cli). Read-only: ~/.hermes code and config (cron jobs,
  how a job runs and where its result is available) — but never read ~/.hermes/.env or any file holding secrets; list
  file names only.
- State: main at 1a1dc4d. Phases 1, 2, 3 done. Live: vocab_tick cron runs every hour from M4, 62 words.
- Operator decisions (2026-11-27 22:19, verbatim):
  - D39 "A": Hermes stays on the MacBook; the cron jobs the operator picks call `os-widget publish` (source "hermes");
    the publish token goes in ~/.hermes/.env; phase 9 reads Hermes first to find the hook point, then shows the operator
    the job list and the content to send before any change.
  - D40 "A": the vocab producer is M4's vocab_tick; no new generator; phase 9 only confirms it is sending.

Work
1. Find where a Hermes cron job finishes and how a command can run after it (hook, wrapper, or job command change).
   List the current cron jobs (name, schedule, what they do) from the jobs file, without secrets.
2. Write the proposal: which jobs (your recommendation), the exact publish command per job (title, summary, link,
   dedupe key hermes:<job>:<run>), where the CLI binary lives, the two variables to add to .env (names only), whether
   the gateway needs a restart, and the backup and rollback steps. Put it in
   plans/261127-2230-m5-hoan-thien/reports/producer-hermes-vocab.md (no token values, no .env contents).
3. Confirm vocab_tick is sending: read-only, count the vocab items created in the last 24 hours and the last one's time
   (read the DB connection the way scripts/acceptance-vocab.sh does; never print it). Add it to the report.
4. Commit the report on main with an explicit `git add` of that one file (docs-only). Then SendMessage the supervisor
   and wait. After the supervisor relays the operator's approval and says the change is applied, you will run the
   phase's check steps as the supervisor then tells you.

Checks
- grep the report for secrets (sb_secret_, eyJhbGci, postgres://, Bearer followed by a long token).
- No process left running.

Rules
- Write scope now: plans/261127-2230-m5-hoan-thien/reports/producer-hermes-vocab.md only. ~/.hermes is read-only for
  you, and its .env and any secret file are not to be read at all.
- No live writes, no restarts, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in commit messages. `git add` explicit paths only.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When the proposal is ready, SendMessage supervisor-project (at most about 20 lines): the hook point, the job list with
your recommendation, the publish command shape, restart need, vocab_tick counts, the report commit SHA, open questions
with your recommendation. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
