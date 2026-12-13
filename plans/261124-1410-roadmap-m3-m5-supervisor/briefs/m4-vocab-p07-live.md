# Brief: m4-vocab-p07-live

You are session "m4-vocab-p07-live". Your only job: do the first part of phase 7 of the vocabulary plan with
`/ak-cook`: live gates G1 (backup + migration push) and G2 (Worker deploy with the Cron Trigger), the cron CPU
measurement on an empty word table, and the acceptance script. A later session does G3/G4 (real words, interval
test) after the widget's 24 h reload count ends. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, phase-07-deploy-va-nghiem-thu-server.md, reports p02-review.md and
  p04-review.md, plans/261123-0159-m1-server/phase-05-deploy-va-nghiem-thu.md and its acceptance report (how M1
  linked, pushed, deployed, and took tokens from Keychain without printing), plans/261122-0754-m0-kiem-chung-worker-rust/
  reports/d-results.md (wrangler tail, cpuTime), scripts/acceptance-server.sh, supabase/migrations/20261124000000_vocab.sql.
- State: main at b44cd2f. All M4 code phases merged: schema 4cc7ee8 (69 pgTAP), Worker route + cron 81fef3a,
  CLI ingest words/book. cargo 197, swift 188. wrangler is not installed globally (use `npx wrangler` as M1 did).
- Operator answer D16 (2026-11-24 15:2x, ledger file, verbatim "A"): allow G1–G4 in order once the code is merged;
  G5 (pg_cron fallback) needs a new question. G1 = `supabase db dump --linked` to a file outside the repo, then
  `supabase db push`; G2 = `npx wrangler deploy` with `[triggers]` */5, rerun acceptance-server.sh, measure cron CPU
  with `wrangler tail` for 1 h; G3 = real words; G4 = temporary interval change, restored afterwards.
- Supervisor decision (2026-11-24 15:2x): the widget's 24 h reload count runs from 2026-11-24 15:28:48 to
  2026-11-25 15:28:48 (operator D11: M3 closes only after the full count; D9 threshold ≤40 reloads/24 h). Real vocab
  cards would add reloads, so in THIS session do NOT ingest any words into the live database (no G3, no acceptance
  criteria 2–4) and do not change `settings` (no G4). With an empty word table the cron only answers `empty` and
  creates no item. acceptance-server.sh publishes a few test items: note their count and times in your report so the
  day count can explain them.
- Running in parallel: m3-widget-p06-run (installed app, scripts/acceptance-widget.sh, branch widget-acceptance).
  Do not touch its files.

Work
1. Branch `vocab-acceptance` in a worktree at /Users/onedayin20902/personal/os-widget-wt/vocab-acceptance from main.
2. G1: confirm `supabase link` points at the project the M1 report names (do not relink to another). Dump the live DB
   to a file outside the repo (e.g. ~/Backups/os-widget/before-vocab-<date>.sql, mode 600) and check it is non-empty
   and contains the items table. Then `supabase db push`; it must apply only 20261124000000_vocab.sql. Check
   `select key, value from settings` has the six keys with the decided defaults (rotate, normal, 86400, 60 min, ...)
   and that anon cannot read vocab_words/settings (PostgREST with the anon/publishable key → error or empty).
3. G2 (only after G1 passed): build and `npx wrangler deploy` from crates/worker; record total and gzip size lines;
   confirm the */5 trigger (`npx wrangler triggers` or deploy output). Rerun scripts/acceptance-server.sh against the
   deployed Worker: must PASS as before.
4. Run `npx wrangler tail os-widget --format json` into a file outside the repo for at least 1 hour (≥ 12 cron runs).
   Record runs, cpuTime p50 and max, outcomes other than ok (esp. exceededCpu), and the `vocab.tick status=` lines
   (expected `empty`). If any run is exceededCpu: stop, report; do not do G5.
5. Write scripts/acceptance-vocab.sh per the phase file (criteria 2–5, PASS/FAIL each, exit 1 on FAIL, tokens from
   env via mode-600 header files, nothing printed). Run only criterion 5 (read-only live check + `supabase test db`
   locally) now; criteria 2–4 run in the later session. `bash -n` and shellcheck clean.
6. Write plans/261124-1415-m4-vocab/reports/acceptance-server.md with what you did (env, commit deployed, backup path
   and size — not its content, push output, settings, deploy sizes, acceptance-server output, CPU numbers, criterion
   5) and a "Còn lại" section for G3/G4. Commit the script and the report on your branch; do not merge.

Rules
- Write scope: the branch/worktree, scripts/acceptance-vocab.sh, the report; live changes only G1 and G2 above.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/.
- Secrets: tokens, keys and DB connection strings come from Keychain/env inside the command that needs them; never
  echo them, never write them to the repo or report, never paste them in a message. Run the phase file's secret
  grep before each commit.
- No ingest into the live DB, no settings change, no delete of live data, no `supabase db reset --linked`, no
  `wrangler secret put` unless the M1 report shows a secret is missing (then stop and ask the supervisor). No GitHub,
  no push of git.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths.
- Stop every process you start (the wrangler tail after its hour; any local supabase stack).
- Do not wait on interactive questions. If a step needs an operator action (a login prompt, a browser auth), stop and
  SendMessage supervisor-project with the exact action needed.

When done, SendMessage supervisor-project (at most about 25 lines): G1 result (backup path and size, migrations
applied, settings), G2 result (deploy sizes, trigger, acceptance-server), CPU numbers, criterion 5, branch head SHA,
test items acceptance-server published (count, times), report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
