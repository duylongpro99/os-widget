# Brief: pack-import-p03-cook

You are session "pack-import-p03-cook". Your only job: implement phase 3 (Worker pack routes, and the removal of `POST /vocab/words`) of the pack import plan with /ak-cook, on your own branch and worktree. You do NOT merge to main and you deploy nothing.
The supervisor is session "Enrichment pipeline roadmap supervisor". A later session, "pack-import-p03-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese (code, comments and commits in English).
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-03-worker-pack-routes.md; phase-02 (the SQL functions you call; merged) and supabase/migrations/20261213000000_pack_import.sql (signatures and return shapes of pack_list, pack_create, pack_update, pack_info, pack_import, and how an unknown slug is reported: an error at path `pack` inside `{"errors": …}`, not a raise); crates/worker/src/{lib,auth,supabase,vocab,items}.rs; docs/architecture.md §4.1 and §8 (10 ms CPU).
- State: main is at 77e285e (phases 1, 2 and 5 merged; `vocab_upsert` is dropped in the migration, the Worker still calls it until you remove the route). cargo 238 passed, swift 519 in 46 suites, `supabase test db` 197/197.
- Supervisor decisions (binding):
  1. Unknown slug: the phase says 404. `pack_import` reports an unknown pack as an error at path `pack` (accepted in phase 2). Map it like this: for `GET`/`PATCH /packs/{slug}` return 404 when SQL says the pack does not exist; for import, return 404 `{"error":"pack not found"}` when the only error path is `pack` with the not-found message, otherwise 422 with the SQL body. Say in your report exactly which SQL result you match on (file:line in the migration).
  2. Local runs use a local Supabase and a `.dev.vars` in YOUR WORKTREE's crates/worker holding local-only values: `SUPABASE_URL` and the local service role key printed by `supabase status`, and made-up `PUBLISH_TOKEN`/`CLIENT_TOKEN` for the test. `.dev.vars` is git-ignored; never commit it, never copy live tokens or the live service role key into it, delete it at the end. Never open the main checkout's `.env*` files. `SUPABASE_URL` for `wrangler dev` may need to override the `wrangler.toml` var: use `.dev.vars` or `--var`, never edit `wrangler.toml`'s live URL.
  3. Nothing live: no `wrangler deploy`, no `wrangler secret`, no `--remote`, no `supabase db push` or `--linked`.
- Running in parallel: nothing in this plan (phase 4 waits for you). Other sessions share this machine, also ones you do not know about; another project may run its own `wrangler dev` (see `pgrep -fl "wrangler|workerd"`): do not stop processes you did not start, and use a port nobody listens on (check with `lsof -i :<port>`).

Work
1. Create branch `pack-import-worker-routes` and worktree /Users/onedayin20902/personal/os-widget-worktrees/pack-import-worker-routes from main 77e285e. Work only there.
2. Phase 3 tasks 1–6 as the phase file says, with the decisions above.
3. Task 4/5 local runs: start Supabase if it is not running (through heavy-run), `supabase db reset` so the phase 2 migration is applied, then `wrangler dev` (local mode) against it. Import a valid fixture (dry run and real), an invalid fixture (422 with the SQL errors), an unknown slug (404), a body over 5 MB (413), a client token (403), no token (401), and measure the CPU of a 2,000-item import (wrangler dev's CPU figure, or the method the earlier reports used; name it). `POST /vocab/words` → 404; `__scheduled` logs one `vocab.tick status=…` line.
4. Stop `wrangler dev`, stop Supabase if you started it, delete `.dev.vars`.
5. Commit in small conventional commits.
6. Out of scope: CLI (`crates/cli`, the `ingest` command stays until the next phase), app, docs/architecture.md (phase 6), SQL changes (if the SQL needs a change, report it with your recommendation; do not edit migrations).

Checks
- Heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command>'`, started with `run_in_background`, from your worktree: `supabase start`, `supabase db reset`, `supabase test db`, the 2,000-item import run, and the full suite `cargo test --workspace -j 2 -- --test-threads=2`. A `wrangler dev` server itself is a long-running process: start it with `run_in_background` (not through heavy-run), track its PID, stop it when done.
- Every cargo call carries `-j 2` and `-- --test-threads=2` (the operator's guard hook refuses more). One targeted `cargo test -p worker -j 2 -- --test-threads=2` may run without the lock.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop; do not work around it. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- `git grep -n 'vocab/words\|vocab_upsert' -- crates/worker crates/envelope` finds only the 404 test.
- No plan, phase or decision IDs in code, comments, test names, commit messages or the branch name.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope (worktree only): crates/worker/src/**, crates/envelope/src/vocab.rs and crates/envelope/tests/vocab.rs (doc comments only, as the phase says), Cargo.lock if needed, your report under plans/reports/. Do not touch: crates/cli/**, apps/**, supabase/**, docs/**, crates/worker/wrangler.toml, the main checkout, live systems.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only. Never merge to main; leave the branch and worktree for review.
- No GitHub, no push. Stop every process you start (`pgrep -fl "wrangler|workerd"` shows none of yours; `docker ps` shows no supabase container you started).
- Secrets: none from the vault. Never open a `.env*` file; never print a credential; the local service role key from `supabase status` is a local default but still goes only into `.dev.vars`, not into a report, commit or message.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/cook-261212-pack-import-worker-routes.md (in your worktree, committed on your branch) in Vietnamese.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and commits; files changed; cargo count (against 238) and `supabase test db`; file:line of each route arm, the import body assembly, the 413 check, the unknown-slug mapping (and the SQL line it matches); the local run results per case with status codes; the 2,000-item CPU figure and how it was measured; `POST /vocab/words` 404 and the tick log line; processes stopped and `.dev.vars` deleted; deviations and questions. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
