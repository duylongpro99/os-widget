# Brief: pack-import-p01-review

You are session "pack-import-p01-review". Your only job: review branch `pack-import-schema-and-item-kinds` (phase 1 of the pack import plan) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff`, mark phase 1 done, remove the worktree and branch, and write a report.
The supervisor is session "Enrichment pipeline roadmap supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, on branch main). Branch worktree: /Users/onedayin20902/personal/os-widget-worktrees/pack-import-schema-and-item-kinds. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-01-input-schema-and-item-kinds.md; phase-02 (SQL reuses the fixtures and is the authoritative validator), phase-05 (app mirrors the kind rule). The cook's report on the branch: plans/reports/cook-261212-pack-import-schema-and-item-kinds.md.
- State: main is at 9efdb34 (plan revised: ingest is retired later in phases 2–4, phase 7 moved out; phase 1 unchanged). The branch has 4 commits from 4099de3 (1addf08, f354651, 197c7c7, b09e549) and merges cleanly into main (checked with merge-tree). Cook reported cargo 237 passed, 0 failed (main: 218).
- Supervisor decisions on the cook's notes and questions (apply them; they are not open):
  - Tests ran with `-j 2`, because the operator's test-run guard hook refuses `-j` above 2. That is now the project limit.
  - Q1 (should SQL store a word's entry without `kind`?): yes. The phase 2 SQL builds `entry` with `kind` left out when it is `word`, exactly as Rust serializes, so re-imports compare equal and old bodies stay byte-identical. If the format doc or the fixtures README says anything else, fix it on the branch; the phase 2 brief will carry the rule.
  - Q2 (invalid/items-too-many.json, 256 KB): keep it as a fixture; it is the shared case for the 2,000-item cap and phase 2's pgTAP reads the same file.
  - Accepted deviations: extra fixtures long-text (200 chars) and mixed; an explicit `"kind":"word"` re-serializes without the key; empty `context` accepted; no `$id` in the schema.
- Other sessions share this machine. Heavy commands take turns: see Checks.

Work
1. Review the branch diff against main for correctness, the phase 1 acceptance (format doc and schema match the phase's rule table; one invalid fixture per rule; old bodies byte-identical; check_vocab requires ipa/pos only for word; compile fixes only in crates/cli and crates/worker), test quality (make one deliberate mutation, e.g. drop the word-only rule, and confirm a test fails; revert it), and that `docs/architecture.md` states the new vocab rule correctly.
2. Fix small findings yourself on the branch, each as its own commit with a test when it changes behaviour. A finding that needs an operator decision: report it with your recommendation and do not merge.
3. Merge: in the main checkout, `git merge --no-ff pack-import-schema-and-item-kinds` with a conventional merge message. Do not commit or stage any other file of the main checkout: it holds the operator's uncommitted files (.claude/settings.json, .gitignore, docs/design/, docs/tickets/, other plans, todo.md) that must stay as they are.
4. Mark phase 1 done: Status `Completed` (or the plan's done word) in the plan.md Phases table and `status: completed` in phase-01's front matter, with its checkboxes ticked; commit those two files to main.
5. Remove the worktree (`git worktree remove`) and delete the branch.
6. Out of scope: phases 2–6.

Checks
- Full suite on the merged main: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cargo test --workspace -j 2 -- --test-threads=2 && cd apps/macos/OSWidgetKit && swift test'`, started with `run_in_background`. Run the full suite and every other heavy command only this way: it waits while another session's heavy run is going, for up to 30 minutes.
- Every cargo call, targeted ones too, carries `-j 2` and `-- --test-threads=2`. One targeted `cargo test -p envelope -j 2 -- --test-threads=2` may run without the lock.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a test command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in code, comments, test names, commit messages.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: the branch (its files: crates/envelope/**, crates/cli/src/**, crates/worker/src/**, docs/pack-import-format.md, docs/schemas/pack-import.schema.json, docs/architecture.md, Cargo.lock), the merge into main, plans/261202-1505-enrichment-pipeline/plan.md and phase-01-input-schema-and-item-kinds.md (done marks only), and your report. Do not touch apps/**, supabase/**, other plan files, live systems.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only.
- No GitHub, no push. Stop every process you start.
- Secrets: none. Never open a `.env*` file; never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/code-review-261212-pack-import-schema-and-item-kinds.md in Vietnamese and commit it to main (with the done marks or separately).

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark commit and report commit SHAs; findings and the fix commits (SHA each); the mutation you ran and its result; test counts from the heavy-run output (cargo and swift, against 237/502); worktree and branch removed; anything that needs the operator. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
