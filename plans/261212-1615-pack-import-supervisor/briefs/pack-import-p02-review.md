# Brief: pack-import-p02-review

You are session "pack-import-p02-review". Your only job: review branch `pack-import-sql` (phase 2, import SQL migration and the retirement of `vocab_upsert`) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff`, mark phase 2 done, remove the worktree and branch, and write a report.
The supervisor is session "Enrichment pipeline roadmap supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, on branch main). Branch worktree: /Users/onedayin20902/personal/os-widget-worktrees/pack-import-sql. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md, phase-02-import-sql-migration.md, phase-01 (rule table), docs/pack-import-format.md, crates/envelope/src/vocab.rs (how Rust serializes a body), the cook's report on the branch plans/reports/cook-261212-pack-import-sql.md, and the diff.
- State: main is at 2acf679 or later (phase 5 merged as 8510cc9; its review may still commit its report to main while you work: that is expected, no overlap). Branch: 6918099, 9059e21, 3ec5e82, 698b5c2; merges cleanly. Cook reported `supabase test db` 196/196, cargo 238, apply → down → apply OK, 2,000-item dry run 0.34 s, real import 0.40 s; local Supabase was stopped at the end.
- Supervisor decisions given to the cook (binding): entry leaves `kind` out for a word (migration :364); `vocab_tick` summary falls back to the kind when `pos` is missing (:774), down script restores the original; `vocab_upsert` dropped (:838); the 256 KB items-too-many fixture is kept; fixtures reach pgTAP through scripts/pack-import-pgtap.sh, which embeds them into supabase/tests/pack_import_fixtures.test.sql, with `--check` for staleness and the Rust guard crates/envelope/tests/pgtap_fixtures.rs.
- Supervisor decision on the cook's concern: the Rust guard compares only fixture names, so editing a fixture's content without regenerating is caught only by `--check`. Extend the guard so it also fails when the embedded content differs from the fixture file (for example: the generator writes each fixture's JSON, without `_expect`, in a form the Rust test can parse back and compare as JSON values with the file minus `_expect`). Keep it simple; one test file, no new dependency beyond what envelope's dev-dependencies already have.
- Cook deviations to judge: advisory lock key prefixed 'os-widget.pack_import:'; synonyms/antonyms/examples always present in entry (as old bodies); an unknown slug returns an error at path `pack` instead of raising.
- The Worker still calls `vocab_upsert` until the next phase removes its route; the Worker is not deployed between phases, so that is expected.
- Other sessions share this machine. Heavy commands take turns: see Checks.

Work
1. Review correctness and safety: every rule of the phase 1 table is checked in SQL with the right path; all-or-nothing on any error; error cap 200 plus `more`; classification added/updated/unchanged; entry built so a re-import compares equal and old bodies are byte-identical (compare with Rust serialization for a word, an idiom and a body with empty optionals); write order so the reset trigger does not clobber the target-lang row; `other_langs_reset` count; advisory lock; `security invoker`, `set search_path = ''`, grants to `service_role` only, nothing to anon/authenticated; the down script restores `vocab_upsert` and the original `vocab_tick` with their grants; ported tests keep every trigger assertion.
2. Run one deliberate mutation (e.g. let `pack_import` write when one item has an error, or keep `kind` for a word) and confirm a pgTAP test fails; revert.
3. Extend the Rust guard as decided above; prove it fails when one fixture's content changes without regenerating, then passes after regenerating.
4. Fix small findings on the branch, each its own commit with a test. A finding that needs an operator decision: report it with your recommendation and do not merge.
5. Merge: in the main checkout, `git merge --no-ff pack-import-sql` with a conventional merge message. Do not stage or commit any other file of the main checkout (the operator's uncommitted files stay as they are).
6. Mark phase 2 done: Status `Completed` in the plan.md Phases table and `status: completed` in phase-02's front matter with its checkboxes ticked; commit those two files to main.
7. Remove the worktree and delete the branch. Stop the local Supabase stack if you started it.
8. Out of scope: Worker, CLI, app, docs/architecture.md, any live database (`supabase db push`, `--linked`): forbidden.

Checks
- Heavy commands only through `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command>'`, started with `run_in_background`: `supabase start` (only if `supabase status` says it is not running), `supabase db reset`, `supabase test db`, and the full suite on the merged main `cargo test --workspace -j 2 -- --test-threads=2 && cd apps/macos/OSWidgetKit && swift test`.
- Every cargo call carries `-j 2` and `-- --test-threads=2`; one targeted `cargo test -p envelope --test pgtap_fixtures -j 2 -- --test-threads=2` may run without the lock.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in SQL, code, comments, test names, commit messages.
- A flaky test: rerun it alone and report it; do not edit the test to pass. Known flaky under load: swift VocabTests.audioThatDoesNotStartInTimeIsSpoken.

Rules
- Write scope: the branch (supabase/migrations/20261213000000_pack_import.sql, supabase/rollback/20261213000000_pack_import.down.sql, supabase/tests/**, scripts/pack-import-pgtap.sh, crates/envelope/tests/pgtap_fixtures.rs, the cook's report), the merge into main, plans/261202-1505-enrichment-pipeline/plan.md and phase-02-import-sql-migration.md (done marks only), your report. Do not touch apps/**, crates/worker/**, crates/cli/**, docs/**, fixtures (if one is wrong, tell the supervisor), other plans, live systems.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only.
- No GitHub, no push. Stop every process you start (`docker ps` shows no supabase container you started).
- Secrets: none. Never open a `.env*` file; never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/code-review-261212-pack-import-sql.md in Vietnamese and commit it to main.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark and report commit SHAs; findings and fix commits (SHA each); the mutation and its result; the guard change and its fail/pass proof; `supabase test db` count and the full-suite counts (cargo against 238, swift against 519); worktree and branch removed, Supabase stopped; anything that needs the operator. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
