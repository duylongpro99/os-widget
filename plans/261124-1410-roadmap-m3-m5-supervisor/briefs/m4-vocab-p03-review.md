# Brief: m4-vocab-p03-review

You are session "m4-vocab-p03-review". Your only job: review branch `vocab-envelope-checks` (phase 3 of the
vocabulary plan) with `/ak-code-review`, fix small findings on the branch, merge it into main with `--no-ff`, mark
phase 3 done in the plan, remove the worktree and branch, and report. The supervisor is session
"supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, plans/261124-1415-m4-vocab/phase-03-envelope-kiem-tu-vung.md,
  the cook report on the branch (plans/261124-1415-m4-vocab/reports/p03-cook.md), docs/architecture.md §3 and §4.2,
  crates/envelope/**, and the vocab bodies used in crates/worker tests, crates/cli tests, scripts/acceptance-server.sh.
- Branch: `vocab-envelope-checks`, head 7634cbc, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-envelope-checks,
  based on main e93a2d5. Cook reports: cargo test -p envelope 46, workspace 105, clippy -D warnings clean, wasm32
  build ok. New public API: `parse_vocab(&serde_json::Value) -> Result<VocabBody, EnvelopeError>` and
  `check_vocab(&VocabBody, prefix: &str) -> Result<(), EnvelopeError>`, re-exported from `envelope`.
- Contract change to judge: ipa and pos must be non-blank and word single-line. The deployed Worker keeps the old
  rules until the vocab deploy step (operator-gated); check that no existing producer, test or acceptance script
  sends a vocab body that the new rule rejects, and that a missing definition still reports field
  `body.meanings[0]`.
- Running in parallel: m3-widget-p01-review (merging apps/macos widget target into main) and m3-widget-p02-cook
  (apps/macos). Disjoint files; if main moved, merge main into your branch before the final test run.

What to check
- Rules match the phase file and architecture §3.2; error `field` paths are correct with and without prefix.
- Tests are real: run one quick mutation (e.g. drop the ipa check) and confirm a test fails, then revert.
- `cargo test --workspace` (≥105), `cargo clippy --workspace -- -D warnings`, and
  `cargo build -p envelope --target wasm32-unknown-unknown`.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Then in the main checkout: `git merge --no-ff vocab-envelope-checks`; mark phase 3 "Completed" in plan.md's phases
  table and in the phase file; rerun `cargo test --workspace` and `cd apps/macos/OSWidgetKit && swift test` on main;
  `git worktree remove` the worktree and `git branch -d vocab-envelope-checks`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-03 status, your
  report at plans/261124-1415-m4-vocab/reports/p03-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No deploy, no Supabase/Cloudflare, no GitHub, no push, no network.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit
  paths only.
- Stop every process you start.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, merge commit SHA, status commit SHA, test counts on main after merge, worktree/branch removed, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
