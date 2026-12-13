# Brief: pack-import-p02-cook

You are session "pack-import-p02-cook". Your only job: implement phase 2 (import SQL migration, including the retirement of `vocab_upsert`) of the pack import plan with /ak-cook, on your own branch and worktree. You do NOT merge to main.
The supervisor is session "Enrichment pipeline roadmap supervisor". A later session, "pack-import-p02-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese (SQL, comments and commits in English).
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md, phase-02-import-sql-migration.md, phase-01-input-schema-and-item-kinds.md (rule table; phase 1 is merged), docs/pack-import-format.md, crates/envelope/tests/fixtures/pack-import/README.md and the fixtures, crates/envelope/src/vocab.rs (how Rust serializes a body), supabase/migrations/20261203000000_language_packs.sql (house pattern, triggers, `pack_word_body`, `vocab_upsert`, `vocab_tick`), supabase/tests/*.sql, docs/setup-guide.md around line 219 (local Supabase commands).
- State: main is at b0d1ee5 (phase 1 merged: dafb832). `cargo test --workspace -j 2 -- --test-threads=2` passes 237; `swift test` passes 502 in 45 suites.
- Supervisor decisions you must apply (not open):
  1. `entry` leaves `kind` out when it is `word` (exactly as Rust serializes: `skip_serializing_if = Kind::is_word`), and leaves out null or empty optional keys, so a re-import compares equal and old bodies stay byte-identical. phase-02 line 43 lists `kind` unconditionally: follow this rule instead.
  2. `vocab_tick` builds the item `summary` as `'(' || (body ->> 'pos') || ') ' || left(first_def, 140)` (language_packs.sql:482), which is NULL for an idiom without `pos`. Your migration redefines `vocab_tick` (`create or replace`, same signature, same grants) so the label falls back to the kind when `pos` is missing (`coalesce(body->>'pos', body->>'kind')`; a body without both is a word and always has `pos`). The down script restores the original definition. Add a pgTAP case: an idiom without `ipa`/`pos` picked by `vocab_tick` gives a non-null summary starting with `(idiom) `. Check `pack_word_body` and the rest of `vocab_tick` for any other use of `ipa`/`pos` that breaks on a missing key, and fix it the same way.
  3. The fixture `invalid/items-too-many.json` (256 KB) is kept; the pgTAP case reads the same fixture content.
  4. pgTAP cannot read files from the repo directly: generate the per-fixture cases from the fixture files with a small script committed beside the test (e.g. `supabase/tests/` is pgTAP only, so put the generator in `scripts/` and the generated SQL in `supabase/tests/`), or embed the fixture JSON; either way a test must fail if a fixture is added without a case. Pick one, say which in your report.
- The operator retired `os-widget ingest` and `POST /vocab/words` (2026-12-12); in this phase only the SQL side changes (drop `vocab_upsert`, port its tests). The Worker route still calls it until phase 3: that is expected, the Worker is not deployed between phases.
- Running in parallel: "pack-import-p05-cook" on apps/macos/** only. Do not touch apps/**. No shared files.
- Other sessions share this machine, also ones you do not know about. Heavy commands take turns: see Checks.

Work
1. Create branch `pack-import-sql` and worktree /Users/onedayin20902/personal/os-widget-worktrees/pack-import-sql from main b0d1ee5. Work only there.
2. Phase 2 tasks 1–6 as the phase file says, with the decisions above: migration `supabase/migrations/20261213000000_pack_import.sql`, rollback `supabase/rollback/20261213000000_pack_import.down.sql`, `supabase/tests/pack_import.test.sql`, ports of `language_packs.test.sql` and `vocab_tick.test.sql`.
3. Local Supabase: if `supabase status` (from the worktree) shows it is not running, start it with heavy-run (below). Run `supabase db reset`, then apply → down → apply as the phase says, then `supabase test db`. Measure a dry run of a 2,000-item file (time it) and record it.
4. Stop the local Supabase stack you started (`supabase stop`) when you are done, unless it was already running when you began.
5. Commit in small conventional commits.
6. Out of scope: Worker, CLI, app, docs/architecture.md (phase 6 owns the docs), any live database (`supabase db push`, `--linked`): forbidden.

Checks
- Heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command>'`, started with `run_in_background`, from your worktree: `supabase start`, `supabase db reset`, `supabase test db`, and the full suite `cargo test --workspace -j 2 -- --test-threads=2`. It waits while another session's heavy run is going, for up to 30 minutes.
- Every cargo call carries `-j 2` and `-- --test-threads=2` (the operator's guard hook refuses more).
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop; do not work around it. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in SQL, comments, test names, commit messages or the branch name.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope (worktree only): supabase/migrations/20261213000000_pack_import.sql, supabase/rollback/20261213000000_pack_import.down.sql, supabase/tests/**, scripts/<your fixture-to-pgTAP generator> if you choose that, and your report. Read-only: crates/envelope/tests/fixtures/** (if a fixture is wrong, tell the supervisor; do not edit it). Do not touch: apps/**, crates/**, docs/**, plans/** (other than your report), the main checkout, any live system.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only. Never merge to main; leave the branch and worktree for review.
- No GitHub, no push. Stop every process you start (`docker ps` shows no supabase container you started, unless it was running before).
- Secrets: none. Never open a `.env*` file; never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/cook-261212-pack-import-sql.md (in your worktree, committed on your branch) in Vietnamese.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and commits; files changed; `supabase test db` result (tests passed/total) and the cargo count; apply → down → apply result; the 2,000-item dry-run time; file:line of `pack_import`, the `kind`-for-word rule in the entry builder, the `vocab_tick` summary fallback and the `drop function vocab_upsert`; how fixtures reach pgTAP; whether Supabase was running before and is stopped now; deviations and questions. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
