# Brief: pack-import-p04-review

You are session "pack-import-p04-review". Your only job: review branch `cli-pack-commands` (phase 4: CLI `pack` commands, Excel reader/template writer, removal of `os-widget ingest`) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff`, mark phase 4 done, remove the worktree and branch, and write a report. Nothing live.
The supervisor is session "Enrichment pipeline roadmap supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, on branch main). Branch worktree: /Users/onedayin20902/personal/os-widget-worktrees/cli-pack-commands. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-04-cli-pack-commands.md; docs/pack-import-format.md (Excel layout; the branch edits it); crates/worker/src/packs.rs on main (the contract: dry_run required true|false; 200/422/404/413/400/502; 401/403; create 409); the cook's report on the branch plans/reports/cook-261212-cli-pack-commands.md; the diff.
- State: main is at 3f1a868 (phases 1, 2, 3, 5 merged). Branch: 3a20c50, c4ac031, a6dc178, b0f4e18, 1bc0e9a, 3c70d98 from 3f1a868; merges cleanly. New deps calamine 0.40.0 and rust_xlsxwriter 0.105.0 (no features). Cook reported cargo 187 passed, 1 ignored (243 before: 90 ingest tests removed, 34 added), clippy clean, `bash -n` ok, `git grep ingest` only the rejection test (main.rs:633), and a full local run against wrangler dev + local Supabase with the expected results.
- Supervisor decisions (binding): Text format for every template cell and an error naming the column to format as Text for number/date cells; the CLI checks the slug form before building a URL (accepted); docs/pack-import-format.md cell notation changed to `items!R<n> (<column>)` (accepted).
- Note from the cook for the docs phase, not yours to change: a second-target file (ja) must repeat the source part of each item exactly; any difference resets that item's other languages to pending. Check that the CLI's import report shows `other_langs_reset` clearly so the user notices.
- Other sessions share this machine. Heavy commands take turns: see Checks. Another project may run its own `wrangler dev`: never stop a process you did not start.

Work
1. Review: Excel reader (sheet names, exact header, continuation rows, item-level cells on continuation rows rejected, multi-value cells split one per line with `\r\n` normalized and blanks dropped, fully blank rows skipped, number/date cells rejected, cells outside the header columns); the row/column map and SQL path → `items!R<n> (<column>)` mapping for every path shape SQL returns (item fields, meanings[i], examples, translation.*); JSON files show the JSON path; exit codes (2 invalid input or 422/404, 1 other; check against the existing `Report` conventions in main.rs); token only from the env, never a flag, never printed; the template writer (one word, one idiom, one collocation; header from the pack with `--pack`); the fixture xlsx files are generated from the JSON fixtures and a test fails on drift; `ingest` fully removed (module, fixtures, Command variant, arg types, tests) and `scripts/acceptance-vocab.sh` criteria 2–3 gone with `bash -n` passing; no dependency left that only ingest used (`cargo machete` if installed, else check Cargo.toml by hand).
2. Run one deliberate mutation (e.g. map an error to the wrong row, or accept a number cell) and confirm a test fails; revert.
3. Fix small findings on the branch, each its own commit with a test. A finding that needs an operator decision: report it with your recommendation and do not merge.
4. Merge: in the main checkout, `git merge --no-ff cli-pack-commands` with a conventional merge message. Do not stage or commit any other file of the main checkout.
5. Mark phase 4 done: Status `Completed` in the plan.md Phases table and `status: completed` in phase-04's front matter with its checkboxes ticked; commit those two files to main.
6. Remove the worktree (ignored build output inside it may need `git worktree remove --force`; use it only if ignored files are the only blocker) and delete the branch.
7. Out of scope: Worker, SQL, app, docs/architecture.md and docs/setup-guide.md, anything live.

Checks
- Full suite on the merged main: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cargo test --workspace -j 2 -- --test-threads=2 && cd apps/macos/OSWidgetKit && swift test'`, started with `run_in_background`. Also `cargo clippy -p <cli package> -j 2` clean.
- Every cargo call carries `-j 2` (and `-- --test-threads=2` for tests). One targeted cargo test of the CLI package may run without the lock.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in code, comments, test names, commit messages.
- A flaky test: rerun it alone and report it; do not edit the test to pass. Known flaky under load: swift VocabTests.audioThatDoesNotStartInTimeIsSpoken.

Rules
- Write scope: the branch (crates/cli/**, Cargo.lock, scripts/acceptance-vocab.sh, crates/envelope/tests/vocab.rs doc line, docs/pack-import-format.md, the cook's report), the merge into main, plans/261202-1505-enrichment-pipeline/plan.md and phase-04-cli-pack-commands.md (done marks only), your report. Do not touch crates/worker/**, supabase/**, apps/**, other docs, other plans, live systems.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only.
- No GitHub, no push. Stop every process you start.
- Secrets: none from the vault. Never open a `.env*` file; never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/code-review-261212-cli-pack-commands.md in Vietnamese and commit it to main.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark and report commit SHAs; findings and fix commits (SHA each); the mutation and its result; full-suite counts (cargo against 187 + any new, swift against 519) and clippy; worktree and branch removed; anything that needs the operator. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
