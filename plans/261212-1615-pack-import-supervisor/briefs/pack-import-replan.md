# Brief: pack-import-replan

You are session "pack-import-replan". Your only job: update the pack import plan with /ak-plan so it carries three operator decisions, and add one follow-up to the web-app plan. You edit plan files only, write no product code, and commit straight to main.
The supervisor is session "Enrichment pipeline roadmap supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, branch main). Timezone: Asia/Saigon. Plan text in English like the existing files; your report in Vietnamese.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and its seven phase files; plans/261202-1503-multi-user-web-app/plan.md (at least "Extension points for the pipeline plan" and its phase list); docs/architecture.md §4 and §4.1 (vocab and routes); docs/setup-guide.md (ingest sections).
- State: main is at 4099de3 (the plan revision, committed by the supervisor). A cook session, "pack-import-p01-cook", is implementing phase 1 right now on branch `pack-import-schema-and-item-kinds` in /Users/onedayin20902/personal/os-widget-worktrees/pack-import-schema-and-item-kinds. Phase 1 is NOT changed by this replan; do not edit phase-01.
- Operator decisions, verbatim (file answers in the pending-decisions ledger, recorded 2026-12-12 16:20):
  - Plan open question 1 (keep or retire `os-widget ingest words|book` and `POST /vocab/words`): **"B"** = retire them in this plan so import is the only writer of pack items: remove the Worker route, the CLI commands, their tests and their docs. The question estimated 3–4 hours added to the Worker and CLI phases.
  - Plan open question 2 (export command): **"A"** = no export in this plan; it is a follow-up.
  - Phase 7 (web import page, waits on the web-app plan): **"update followup vào web app plan"** = phase 7 leaves this plan; it becomes a follow-up recorded in the web-app plan.
  - Phase 6 live work: **"A"** = the phase 6 session itself installs the app, takes the backup, checks `supabase migration list --linked`, pushes the migration and deploys the Worker with the logins already on this machine and the publish token as ingest reads it today (never printed); at the end it unpublishes and deletes the test pack `import-test`. The supervisor asks the operator again before the push only if the backup or migration list looks wrong.

Work
1. Find every reader and writer of the ingest path before planning its removal: `git grep -nE 'vocab/words|ingest|vocab_ingest|store_words'` (adapt to the real SQL function names in supabase/migrations/) across crates/, supabase/, scripts/, apps/, docs/ and web/ if it exists. List what calls `POST /vocab/words` and which SQL functions only it uses. The scheduled sender (`vocab_tick` / Cron Trigger) and `pack_word_body` stay.
2. Update plan.md: Decisions (add the three answers with date 2026-12-12 and who decided), Phases table (phase 7 removed from this plan, or kept as a row marked "Moved to the web-app plan" with a link: pick the one the plan tooling handles; the done criterion is that no pending row remains for it here), Success Criteria (C6 moves out with phase 7; add a criterion that `os-widget ingest` and `POST /vocab/words` no longer exist and the docs say import is the only writer), Non-goals (drop "changing os-widget ingest or POST /vocab/words"; add export as a non-goal with "follow-up"), Cross-plan dependencies, file ownership list, Unresolved questions (answer both, or remove them with the answers recorded in Decisions), Revision history (one line for this revision).
3. Put the retirement work in the phases where its files already belong: the Worker route and handler (`crates/worker/src/lib.rs`, `crates/worker/src/vocab.rs` POST part only, keep the tick) in phase 3; the CLI `ingest` subcommands and `crates/cli/src/ingest/**` in phase 4; any SQL function used only by the ingest route dropped in the phase 2 migration with its rollback and pgTAP updates (keep anything `vocab_tick` or the app uses); docs (architecture §4.1 table, setup-guide ingest sections) in phase 6. Give each phase concrete steps, files, tests that prove the route/command is gone (404 for `POST /vocab/words`, CLI rejects `ingest`), and update effort estimates. Keep phase numbering 1–6 unchanged.
4. In plans/261202-1503-multi-user-web-app/plan.md add a short follow-up note: after the web-app plan is done, the pack import web page (the former phase 7 of 261202-1505, its goal, files and steps) is to be done; move or copy the phase-07 file content into that plan folder as a follow-up phase file or a section, whichever fits that plan's structure, and link it from its "Extension points for the pipeline plan". Do not change anything else in the web-app plan.
5. Add an export command line to a follow-up place the plan already uses (Unresolved questions answered → "Follow-up: export").
6. Commit to main: `git add` only the plan files you changed (the two plan folders), one conventional `docs(plans): …` commit. Do not commit any other file of the working tree: the main checkout has the operator's uncommitted files (.claude/settings.json, .gitignore, docs/design/, other plans) that must stay untouched.

Checks
- `git show --stat HEAD` lists only files under plans/261202-1505-enrichment-pipeline/ and plans/261202-1503-multi-user-web-app/.
- `git status --short` afterwards shows the same operator files as before your commit, nothing else changed.
- Every file path you name in a phase exists on main today (`git ls-files <path>`) or is marked Create.
- No heavy commands are needed. Do not run the test suite.

Rules
- Write scope: plans/261202-1505-enrichment-pipeline/** (except phase-01-input-schema-and-item-kinds.md) and plans/261202-1503-multi-user-web-app/**. Do not touch code, docs/, other plans, the cook's worktree, live systems.
- Conventional commit ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No supervisor decision IDs (D5, D6 …) in plan text or the commit message; write the decision itself with its date.
- No GitHub, no push. Secrets: none; never open a `.env*` file.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. Validation questions of ak-plan: put at most 3, only if something is truly undecided, with your recommendation, in your report; do not ask the operator yourself.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/plan-261212-pack-import-replan.md in Vietnamese and include it in the same commit.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: the commit SHA; what the ingest search found (callers and SQL functions to drop, with file:line); which phase got which retirement step; the new effort per phase; what was added to the web-app plan (file and section); any open question with your recommendation. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
