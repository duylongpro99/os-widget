# Brief: pack-import-p04-cook

You are session "pack-import-p04-cook". Your only job: implement phase 4 (CLI `pack` commands, Excel reader and template writer, and the removal of `os-widget ingest`) of the pack import plan with /ak-cook, on your own branch and worktree. You do NOT merge to main and you touch nothing live.
The supervisor is session "Enrichment pipeline roadmap supervisor". A later session, "pack-import-p04-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese (code, comments and commits in English; CLI messages follow the CLI's existing language).
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-04-cli-pack-commands.md; phase-01 "Input schema" and docs/pack-import-format.md (the Excel layout is defined there: sheets `pack` and `items`, the exact header, continuation rows, one value per line, text cells only); crates/envelope/tests/fixtures/pack-import/** and README.md; crates/worker/src/packs.rs and lib.rs on main (the routes, status codes and error bodies you call); the review report plans/reports/code-review-261212-pack-import-worker-routes.md; crates/cli/src/main.rs and crates/cli/src/ingest/**; scripts/acceptance-vocab.sh.
- State: main is at 3f1a868 (phases 1, 2, 3 and 5 merged). cargo 243 passed, swift 519 in 46 suites, `supabase test db` 197/197.
- Worker contract you must follow (merged in the last phase):
  - Routes: `GET /packs`, `POST /packs`, `GET /packs/{slug}`, `PATCH /packs/{slug}`, `POST /packs/{slug}/import?dry_run=true|false`; publish token only (401 none, 403 client token).
  - `dry_run` is required and must be `true` or `false`: always send it.
  - Import answers: 200 with `{added, updated, unchanged, other_langs_reset, dry_run}`; 422 with SQL's `{errors:[{path,message}], more?}`; 404 unknown pack; 413 over 5 MB; 400 invalid JSON; 502 when PostgREST rejects the call. GET/PATCH unknown slug 404; create duplicate 409; bad input 400.
  - The file's `pack` field must equal the slug in the URL (SQL checks it); `pack import <file>` takes the slug from the file's header.
- Supervisor decisions (binding):
  1. Local manual run (task 3) uses a local Supabase and a `.dev.vars` in YOUR WORKTREE's crates/worker with local-only values (local `SUPABASE_URL` and the local service role key from `supabase status`, made-up `PUBLISH_TOKEN`/`CLIENT_TOKEN`), `wrangler dev` in local mode on a free port (check `lsof -i :<port>`), and the CLI pointed at it with `OS_WIDGET_SERVER` and the made-up token as `OS_WIDGET_PUBLISH_TOKEN` set inline on the command. Never use live tokens or URLs. Delete `.dev.vars` and `.wrangler` and stop every process at the end. Another project may run its own `wrangler dev`: do not stop processes you did not start.
  2. Nothing live: no `wrangler deploy`, no `wrangler secret`, no `--remote`, no `supabase db push` or `--linked`.
  3. Also fix the doc comment at crates/envelope/tests/vocab.rs:387 that still names ingest (one-line doc change, allowed in your scope).
  4. The template writer sets every cell of both sheets to Text format; the reader reports a number or date cell as an error that tells the user to format the column as Text (plan risk table).
- Running in parallel: nothing in this plan. Other sessions share this machine. Heavy commands take turns: see Checks.

Work
1. Create branch `cli-pack-commands` and worktree /Users/onedayin20902/personal/os-widget-worktrees/cli-pack-commands from main 3f1a868. Work only there.
2. Phase 4 tasks 1–6 as the phase file says, with the decisions above. Move `FakeServer` before deleting the ingest module.
3. Tests: round trip of every JSON fixture → xlsx → JSON equal to the original (fixtures built by a test helper, never hand-edited); Excel structure errors (missing sheet, wrong header, item-level cell on a continuation row, number cell) reported with `items!R<n> (<column>)`; SQL error paths mapped back to Excel rows; each route and 401/403/404/413/422 against the stub; `ingest` rejected as `InvalidSubcommand`; `--help` without `ingest`.
4. Local manual run: `pack create` → `pack status` → `pack template x.xlsx --pack <slug>` → fill a few rows (a word, an idiom, a collocation, a phrase) → `pack import --dry-run` → `pack import` → re-import (all unchanged) → edit one gloss → 1 updated → a broken file showing row/column errors and exit 2 → `pack targets <slug> vi,ja` and a `target_lang: "ja"` JSON import. Record commands and outputs (no tokens) in your report.
5. Commit in small conventional commits.
6. Out of scope: Worker, SQL, app, docs/architecture.md and docs/setup-guide.md (the next phase writes the docs; you may update docs/pack-import-format.md only if the CLI needs a clarification of the Excel layout, and say so).

Checks
- Heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command>'`, started with `run_in_background`, from your worktree: `supabase start`, `supabase db reset`, `supabase test db`, and the full suite `cargo test --workspace -j 2 -- --test-threads=2`. `wrangler dev` is a long-running server: start it with `run_in_background`, track its PID, stop it when done.
- Every cargo call carries `-j 2` (and `-- --test-threads=2` for tests); the operator's guard hook refuses more. One targeted `cargo test -p os-widget -j 2 -- --test-threads=2` (or the CLI crate's real package name) may run without the lock.
- `bash -n scripts/acceptance-vocab.sh` passes.
- `git grep -nE 'ingest|vocab/words' -- crates/cli scripts` finds only the rejection test.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop; do not work around it. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in code, comments, test names, commit messages or the branch name.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope (worktree only): crates/cli/**, Cargo.lock, scripts/acceptance-vocab.sh, crates/envelope/tests/vocab.rs (the one doc comment), docs/pack-import-format.md (clarifications only), your report under plans/reports/. Do not touch: crates/worker/**, supabase/**, apps/**, other docs, crates/envelope fixtures, the main checkout, live systems.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only. Never merge to main; leave the branch and worktree for review.
- No GitHub, no push. Stop every process you start (`pgrep -fl "wrangler|workerd"` shows none of yours; `docker ps` shows no supabase container you started).
- Secrets: none from the vault. Never open a `.env*` file; never print a credential; local keys only in the worktree-local `.dev.vars`, never in a report, commit or message.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/cook-261212-cli-pack-commands.md (in your worktree, committed on your branch) in Vietnamese.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and commits; files changed and deleted; new dependencies with versions; cargo count (against 243); file:line of the Excel reader's row map, the structure-error checks, the SQL-path-to-row mapping, the import call with `dry_run`, and the `ingest` rejection test; the local run results per step; processes stopped and `.dev.vars` deleted; deviations and questions. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
