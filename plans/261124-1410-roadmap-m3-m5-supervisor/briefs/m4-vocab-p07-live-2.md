# Brief: m4-vocab-p07-live-2

You are session "m4-vocab-p07-live-2". Your only job: finish phase 7 of the vocabulary plan with `/ak-cook`. That
means live gate G3 (real words), live gate G4 with acceptance criterion 4, criteria 2 and 3, the CPU of POST
/vocab/words and of a cron run with status=sent, and the report. All of it goes on the existing branch
`vocab-acceptance`. You do NOT merge. A review session merges after you. The supervisor is session
"supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, phase-07-deploy-va-nghiem-thu-server.md, and on branch
  vocab-acceptance (head 303f94e): plans/261124-1415-m4-vocab/reports/acceptance-server.md (the "Còn lại" section is
  your work list) and scripts/acceptance-vocab.sh. Also read the M4 phase 6 report that lists the 17 sample words
  (grep the reports for the word list), and crates/cli (`os-widget ingest words|book`, `--dry-run`, `--max`, `--origin`).
- State: main at b44cd2f. Worktree /Users/onedayin20902/personal/os-widget-wt/vocab-acceptance (check
  `git worktree list`; recreate from the branch if missing). Live: the migration is applied, the Worker (version bf216bba)
  is deployed with cron */5, the word table is empty, settings are at their defaults (enabled true, interval 60, rotate,
  normal, ttl 86400, last_sent_at null). The backup from before the migration is at
  ~/Backups/os-widget/before-vocab-20261124-{schema,data}.sql.
- Operator decision D16 (2026-11-24 15:2x, ledger file, verbatim "A"): allow G1–G4 in order once the code is merged.
  G3 = the 17 sample words with `ingest words`, then at most 50 "Pride and Prejudice" words (look at `--dry-run`
  first). From then on real vocab cards reach the operator's machine, by default one card every 60 minutes, priority
  normal (the popup may open). G4 = temporarily change `vocab_interval_minutes` on the live DB to 5 and then 15 to
  check criterion 4, with priority low during the check so no popup opens, then restore the old values. G5 (pg_cron)
  needs a new question.
- The widget 24 h count has ended, so real cards are now allowed. Tonight's hourly cards are also the evidence for widget
  checklist item 7, so leave the defaults (interval 60, priority normal, enabled true) in place when you finish.
- Running in parallel: m3-widget-p06-finish (branch widget-acceptance, docs/architecture.md, docs/roadmap.md,
  m3-widget reports). Do not touch its files. Leave log stream PID 6328 alone.

Work
1. Before any live data change, save the current `select key, value from settings` and the vocab_words row count into
   your report. Those are the values you restore.
2. G3: run `ingest words` with the 17 sample words. For the book, use a local plain-text copy of "Pride and Prejudice" if one
   exists. If not, download the Project Gutenberg plain text (public domain) to a file outside the repo. Run `--dry-run`
   first, record the candidate list in the report, then `ingest book --origin "Pride and Prejudice" --max 50`. Record
   stored/skipped counts.
3. Criteria 2 and 3: `scripts/acceptance-vocab.sh <worker-url> 2 3`.
4. G4 and criterion 4: set `vocab_priority` to low first, then run `scripts/acceptance-vocab.sh <worker-url> 4`, which
   sets 5 and then 15 minutes and restores the interval itself. Afterwards restore `vocab_priority` to its saved value
   and check that all six settings equal the values saved in step 1, except `vocab_last_sent_at`. Restore them even if
   the check fails or is interrupted.
5. During steps 2–4, run `npx wrangler tail os-widget --format json` into a file outside the repo. Record the cpuTime of
   POST /vocab/words and of the cron runs with `vocab.tick status=sent` (p50, max, outcomes other than ok). If any run is
   exceededCpu, stop and report; do not do G5.
6. Update plans/261124-1415-m4-vocab/reports/acceptance-server.md: G3, criteria 2–4, CPU, the final settings and
   word count. Replace "Còn lại" with what is truly left (the architecture §8 numbers go to phase 10). Commit on the
   branch. Do not merge, do not change the phase status.

Checks
- `bash -n` and `shellcheck` on acceptance-vocab.sh if you change it. Run the phase file's secret grep before each commit.
- `pgrep -fl "wrangler tail"` must be empty at the end. Stop any local supabase stack you start.

Rules
- Write scope: the vocab-acceptance worktree and branch: scripts/acceptance-vocab.sh and
  plans/261124-1415-m4-vocab/reports/acceptance-server.md. Live changes allowed: only G3 ingest, the criteria 2–3
  script runs, and the G4 settings changes with their restore.
- Not allowed: deleting live data, `supabase db reset --linked`, a new migration, a deploy, `wrangler secret put`, a
  settings value left changed, GitHub, git push.
- Secrets: tokens, keys and DB connection strings come from Keychain or env inside the command that needs them. Never
  echo them, never write them to the repo or the report, never paste them in a message.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, commits or branch names. `git add` explicit paths only.
- Do not wait on interactive questions. If a step needs an operator action (a login, a browser auth), stop and
  SendMessage supervisor-project with the exact action needed.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): G3 counts (stored/skipped for the words and the
book, the source of the book text), criteria 2, 3 and 4 results, the settings before and after, CPU numbers, the live
word count at the end, branch head SHA, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
