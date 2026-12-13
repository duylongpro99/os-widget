# Brief: pack-import-p01-cook

You are session "pack-import-p01-cook". Your only job: implement phase 1 (input schema and item kinds) of the pack import plan with /ak-cook, on your own branch and worktree. You do NOT merge to main.
The supervisor is session "Enrichment pipeline roadmap supervisor". A later session, "pack-import-p01-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese (code, comments and commits in English).
- Read fully: /Users/onedayin20902/personal/os-widget/plans/261202-1505-enrichment-pipeline/plan.md and phase-01-input-schema-and-item-kinds.md in that folder; skim phase-02 (SQL is the authoritative validator and reuses your fixtures), phase-04 (Excel layout) and phase-05 (the app mirrors your `kind` rule). Also docs/architecture.md §4 (vocab rules, ~line 122), crates/envelope/src/vocab.rs and its tests, supabase/migrations/20261203000000_language_packs.sql (how `entry` is stored in `pack_words`).
- State: main is at 4099de3 (plan revision committed). `cargo test --workspace` passes 218 tests; `swift test` in apps/macos/OSWidgetKit passes 502 tests in 45 suites.
- Operator decisions: the owner revised this plan on 2026-12-12 (file import replaces enrichment and machine translation). The plan's "Decisions (owner, 2026-12-12)" section is binding.
- Running in parallel: nothing yet. Other sessions share this machine, also ones you do not know about. Heavy commands take turns: see Checks.

Work
1. Create a branch `pack-import-schema-and-item-kinds` and a worktree for it at /Users/onedayin20902/personal/os-widget-worktrees/pack-import-schema-and-item-kinds (create the parent folder if missing), from main 4099de3. Work only there.
2. Do the phase 1 tasks 1–5 exactly as the phase file says: docs/pack-import-format.md (Vietnamese), docs/schemas/pack-import.schema.json (draft 2020-12), fixtures under crates/envelope/tests/fixtures/pack-import/{valid,invalid}/ with README.md (one invalid file per rule in the table, each with `"_expect": "<path>"`), envelope `Kind` with `#[serde(default)]` = Word and optional `ipa`/`pos` skipped when None, `check_vocab` requiring them only for `word`, the Rust fixture test with `jsonschema` as a dev-dependency of `envelope`, compile fixes in crates/cli and crates/worker only where they read `body.ipa`/`body.pos`, and the `vocab` rules in docs/architecture.md §4.
3. Add the byte-identical serialization test for an old body without `kind` (use a body shaped like a stored `pack_words.entry`; no live database access).
4. Commit in small conventional commits; a behaviour change carries its test.
5. Out of scope: phases 2–7 (no SQL migration, no Worker routes, no CLI `pack` command, no Swift changes). Do not touch `os-widget ingest` behaviour beyond compile fixes.

Checks
- Full suite: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cargo test --workspace -j 4 -- --test-threads=2'`, run from your worktree, started with `run_in_background`. Run the full suite and every other heavy command only this way: it waits while another session's heavy run is going, for up to 30 minutes. You change no Swift code, so `swift test` is not needed.
- Every cargo test call, targeted ones too (`cargo test -p envelope`), carries `-j 4` and `-- --test-threads=2`. A single targeted `cargo test -p envelope -j 4 -- --test-threads=2` may run without the lock; anything wider goes through heavy-run.sh.
- Exit 126, 75 or 73, or "operation not permitted", from the wrapper or cargo: report it to the supervisor and stop. Do not work around it and do not run the command bare.
- Exit 124, or a run that seems hung: check `memory_pressure`, `sysctl vm.swapusage` and `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh --holder`, report what they show, and do not rerun.
- After a restart or a `continue`, do not re-run the test command you were running until the supervisor confirms it is safe.
- `git grep -nE 'phase[- ]?[0-9]|p0[0-9]|D[0-9]+\b' -- <your new and changed files>` shows no plan, phase or decision IDs in code, comments, test names or docs you add; commit messages and branch name carry none either.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope (in your worktree only): crates/envelope/**, crates/cli/src/** and crates/worker/src/** (compile fixes only), docs/pack-import-format.md, docs/schemas/pack-import.schema.json, docs/architecture.md (§4 vocab rules only), Cargo.lock. Do not touch: apps/**, supabase/**, web/**, plans/** (the review marks the phase done), the main checkout's working tree, live data, external accounts.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or gate IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- Never merge to main; leave the branch and worktree in place for review.
- No GitHub. Stop every process you start. Start no second heavy command while one of yours is running.
- Secrets: none in this brief. Never open, `cat`, `grep` or `cut` a `.env*` file, and never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor.
- Write your report to /Users/onedayin20902/personal/os-widget/plans/reports/cook-261212-pack-import-schema-and-item-kinds.md in Vietnamese, inside your worktree's copy of that path and committed on your branch.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and the list of commits; files changed; test counts from the heavy-run output (cargo passed/failed, versus 218 before); the file:line of `Kind`, the optional `ipa`/`pos` and the `check_vocab` rule; the fixture counts (valid, invalid) and how the Rust test uses them; any deviation from the phase file with its reason; questions for the review. Put the detail in the report file. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
