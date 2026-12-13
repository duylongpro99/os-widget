# Brief: pack-import-p03-review

You are session "pack-import-p03-review". Your only job: review branch `pack-import-worker-routes` (phase 3: Worker pack routes and the removal of `POST /vocab/words`) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff`, mark phase 3 done, remove the worktree and branch, and write a report. You deploy nothing.
The supervisor is session "Enrichment pipeline roadmap supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, on branch main). Branch worktree: /Users/onedayin20902/personal/os-widget-worktrees/pack-import-worker-routes. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md, phase-03-worker-pack-routes.md, supabase/migrations/20261213000000_pack_import.sql (the functions the routes call), the cook's report on the branch plans/reports/cook-261212-pack-import-worker-routes.md, crates/worker/src/{lib,auth,supabase,packs,vocab}.rs on the branch, docs/architecture.md §4.1 and §8.
- State: main is at 77e285e (phases 1, 2, 5 merged). Branch: 6bc28f9, 41553fa, f982213, da8d162, 7f55d63, 11e9038 from 77e285e; merges cleanly. Cook reported cargo 242 (main 238: 8 POST tests removed, 12 added), `supabase test db` 197/197, every local case with the right status, 2,000-item import CPU upper bound 9–10 ms per request locally (workerd process CPU over 20 dry runs), tick log line ok, `POST /vocab/words` 404.
- Supervisor decisions on the cook's deviations (accepted; check they are implemented safely, do not undo them):
  1. The RPC body puts `p_file` first and the Worker's `p_slug`/`p_dry_run` after it, so the Worker's values win over keys smuggled into the body. Verify with a test that a body containing `"p_slug"`/`"p_dry_run"`-looking content cannot change the slug or dry-run flag that SQL receives (unit test on the assembled bytes, plus the cook's local evidence).
  2. PGRST202 (unknown function arguments) → 502, not 400.
  3. `dry_run` is required, `true|false`; missing or other value → 400. The CLI phase will always send it.
  4. The Blob/ArrayBuffer forwarding (7f55d63) stays.
  - Unknown slug: 404 for GET/PATCH, and for import only when the sole error is at path `pack` with the message from migration :429; otherwise 422 (supervisor decision given to the cook).
- CPU: 9–10 ms locally is close to the 10 ms limit. Do not try to prove the live figure; the live acceptance phase reads `cpuTime` in `wrangler tail`. If you see a cheap way to lower the Worker's own CPU on import, say it in the report; do not do a large refactor.
- Leftover for later phases (not yours): crates/envelope/tests/vocab.rs:387 still names ingest; crates/worker/build/ (ignored) left by the cook.
- Other sessions share this machine. Heavy commands take turns: see Checks. Another project may run its own `wrangler dev`: never stop a process you did not start.

Work
1. Review correctness and security: role checks (publish only; client 403; none 401) on every pack route; slug validation before any SQL call; the 413 checks (declared length and actual bytes) happen before the RPC; no `serde_json` parse of the file; error mapping (400 invalid JSON, 422 with SQL errors, 404 cases, 409 duplicate, 502 for PostgREST surprises) and that no SQL error text leaks secrets; the removal of `POST /vocab/words` is complete (route, variant, role, handler, `vocab.rs` POST part and tests) while `vocab::tick` and its tests stay; module docs updated.
2. Run one deliberate mutation (e.g. let the client token reach a pack route, or drop the 413 actual-bytes check) and confirm a test fails; revert it.
3. Optional local smoke only if a fix changes request handling: same method as the cook (local Supabase, worktree-local `.dev.vars` with local-only values and made-up tokens, `wrangler dev` on a free port), then stop everything and delete `.dev.vars` and `.wrangler`.
4. Fix small findings on the branch, each its own commit with a test. A finding that needs an operator decision: report it with your recommendation and do not merge.
5. Merge: in the main checkout, `git merge --no-ff pack-import-worker-routes` with a conventional merge message. Do not stage or commit any other file of the main checkout (the operator's uncommitted files stay as they are).
6. Mark phase 3 done: Status `Completed` in the plan.md Phases table and `status: completed` in phase-03's front matter with its checkboxes ticked (note the CPU figure and that the live check is in the live acceptance phase); commit those two files to main.
7. Remove the worktree (the ignored crates/worker/build/ inside it goes with it; use `git worktree remove --force` only if the only blocker is ignored build output) and delete the branch.
8. Out of scope: CLI, app, SQL, docs/architecture.md, anything live (`wrangler deploy`, `wrangler secret`, `--remote`, `supabase db push`, `--linked`): forbidden.

Checks
- Full suite on the merged main: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cargo test --workspace -j 2 -- --test-threads=2 && cd apps/macos/OSWidgetKit && swift test'`, started with `run_in_background`. Also `cargo build -p worker -j 2` shows no dead-code warning. Any `supabase start`/`db reset`/`test db` also through heavy-run.
- Every cargo call carries `-j 2` (and `-- --test-threads=2` for tests). One targeted `cargo test -p worker -j 2 -- --test-threads=2` may run without the lock.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in code, comments, test names, commit messages.
- A flaky test: rerun it alone and report it; do not edit the test to pass. Known flaky under load: swift VocabTests.audioThatDoesNotStartInTimeIsSpoken.

Rules
- Write scope: the branch (crates/worker/src/**, crates/envelope/src/vocab.rs and crates/envelope/tests/vocab.rs doc comments, the cook's report), the merge into main, plans/261202-1505-enrichment-pipeline/plan.md and phase-03-worker-pack-routes.md (done marks only), your report. Do not touch crates/cli/**, apps/**, supabase/**, docs/**, crates/worker/wrangler.toml, other plans, live systems.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only.
- No GitHub, no push. Stop every process you start.
- Secrets: none from the vault. Never open a `.env*` file; never print a credential; local keys only in a worktree-local `.dev.vars`, never in a report, commit or message.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/code-review-261212-pack-import-worker-routes.md in Vietnamese and commit it to main.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark and report commit SHAs; findings and fix commits (SHA each); the smuggled-key test; the mutation and its result; full-suite counts (cargo against 242, swift against 519) and the dead-code check; worktree and branch removed, processes stopped; CPU notes; anything that needs the operator. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
