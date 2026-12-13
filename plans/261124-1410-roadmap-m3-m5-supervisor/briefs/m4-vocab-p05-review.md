# Brief: m4-vocab-p05-review

You are session "m4-vocab-p05-review". Your only job: review branch `vocab-ingest-words` (phase 5 of the vocabulary
plan, CLI `ingest words`) with `/ak-code-review`, fix small findings on the branch, merge it into main with
`--no-ff`, mark phase 5 done in the plan, remove the worktree and branch, and report. The supervisor is session
"supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, plans/261124-1415-m4-vocab/phase-05-cli-ingest-tu-api.md, the cook
  report on the branch (plans/261124-1415-m4-vocab/reports/p05-cook.md), plans/261124-1415-m4-vocab/phase-04*.md (the
  `POST /vocab/words` contract the CLI targets), docs/architecture.md §4.2 and §4.4, crates/cli/**, crates/envelope/src/vocab.rs.
- Branch: `vocab-ingest-words`, head 555c0ad, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-ingest-words,
  based on main bd14774. main has moved since (M3 widget work under apps/macos only). Cook reports: cargo test -p cli
  69, workspace 151, clippy clean; live dry-run with 5 words stored 4 and skipped resilient (missing ipa).
- Supervisor decisions on cook deviations (2026-11-24 15:4x): accepted — dry-run JSON array on stdout with summary on
  stderr; non-word lines skipped as "invalid characters"; no retry on network errors to the dictionary API (only on
  its 429/5xx, as implemented); stop at the first failed batch and print stored/skipped so far; reject empty or
  >200-char origin locally with exit 2. Body sends `"context": null`; `VocabBody.context` is `Option<String>`, so that
  parses. The live round-trip with the real Worker belongs to the deploy/acceptance phase, not here.
- Check especially: exit codes (2 invalid data, 1 other) match the CLI's existing conventions; the publish token is
  read only from OS_WIDGET_PUBLISH_TOKEN and never printed or logged; retry/backoff cannot loop forever; tests use
  fixtures and a local fake server only (no network in `cargo test`); 681+711 new lines — flag anything that should
  be simpler (KISS) but do not rewrite working code for style.
- Tests are real: run one quick mutation (e.g. stop skipping words that fail `check_vocab`) and confirm a test fails,
  then revert.
- Running in parallel: m3-widget-p03-cook and m3-widget-p04-cook (apps/macos, scripts/widget-reload-count.sh,
  plans/261124-1415-m3-widget/plan.md). Disjoint files.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first if needed. Then in the main checkout: `git merge --no-ff vocab-ingest-words`; mark
  phase 5 "Completed" in plan.md's phases table and in the phase file; rerun `cargo test --workspace`,
  `cargo clippy --workspace -- -D warnings` and `cd apps/macos/OSWidgetKit && swift test` on main;
  `git worktree remove` the worktree and `git branch -d vocab-ingest-words`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-05 status, your
  report at plans/261124-1415-m4-vocab/reports/p05-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No deploy, no Supabase/Cloudflare, no real Worker calls, no publish token, no GitHub, no push. At most a handful of
  read-only GETs to api.dictionaryapi.dev if you need to confirm a mapping.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit
  paths only.
- Stop every process you start (fake servers included).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, merge commit SHA, status commit SHA, test counts on main after merge, worktree/branch removed, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
