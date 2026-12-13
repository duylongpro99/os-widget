# Brief: m4-vocab-p06-review

You are session "m4-vocab-p06-review". Your only job: review branch `vocab-ingest-book` (phase 6 of the vocabulary
plan, CLI `ingest book` from a .txt book, plus two review nits from phase 5) with `/ak-code-review`, fix small
findings on the branch, merge it into main with `--no-ff`, mark phase 6 done in the plan, remove the worktree and
branch, and report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, plans/261124-1415-m4-vocab/phase-06-cli-ingest-tu-sach.md, the cook
  report on the branch (plans/261124-1415-m4-vocab/reports/p06-cook.md), plans/261124-1415-m4-vocab/reports/p05-review.md
  (the two nits), docs/architecture.md §3.2, crates/cli/**.
- Branch: `vocab-ingest-book`, head f5c8442, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-ingest-book,
  based on main a727d85. main has moved since (widget work under apps/macos and plans/261124-1415-m3-widget only).
  Commits: 56476aa shared `error_report` (nit a), cec5537 "ok <word>" only after its batch is stored (nit b),
  0f54213 `ingest book` (book.rs, stopwords.rs, subcommand, fixture, 36 tests), f5c8442 report. Cook reports:
  cargo test --workspace 187, clippy clean; live `--dry-run --lookup` on the fixture: 7 picked, 5 stored, 2 skipped
  (missing ipa).
- Operator answer D6 (2026-11-24 14:24, "A"): first book Project Gutenberg "Pride and Prejudice" (#1342), UTF-8 .txt
  kept outside the repo, at most 50 words.
- Supervisor decisions on cook deviations (2026-11-24), all accepted: the common-word cut is min(300, distinct
  words / 10) and only for words seen more than twice; words with no sentence of at least 20 characters holding the
  lower-case form are dropped; no sentence split after Mr./Mrs./Dr.; Gutenberg `_` emphasis stripped; non-UTF-8 book
  exits 2 while `ingest words` keeps exit 1; check_origin/resolve_target/read_text shared with `words`; main.rs edited
  for nit (a). The local round trip with wrangler dev and Supabase belongs to the deploy/acceptance phase.
- Real book: gutenberg.org answered "Temporarily Down for Maintenance" (HTTP 503) at the time of the cook. You may
  try once: download https://www.gutenberg.org/cache/epub/1342/pg1342.txt into your scratchpad (never the repo),
  then run `ingest book --dry-run` and `--dry-run --lookup` with `--max 50` and record words picked, stored, skipped
  by reason. If the site is still down, do not use any mirror: note it in the report and merge anyway; the real-book
  run then happens in the deploy/acceptance phase. Do not change --min-length/--max defaults on that basis alone;
  report a recommendation if the numbers look off.
- Check especially: nit (b) really holds (a failed batch leaves no word reported "ok"); error mapping is identical
  for publish and ingest after the refactor (status → message → exit code); book parsing cannot panic on odd input
  (empty file, no sentences, very long lines, CRLF, BOM); stop-word list and limits are bounded; the publish token
  is read only from OS_WIDGET_PUBLISH_TOKEN and never printed; tests use fixtures and a local fake server only.
  1310 added lines: flag anything that should be simpler (KISS) but do not rewrite working code for style.
- Tests are real: one quick mutation (e.g. drop the context-sentence filter or print "ok" before the batch) and
  confirm a test fails, then revert.
- Running in parallel: m3-widget-p05-cook (apps/macos widget) and m4-vocab-p08-cook (apps/macos/OSWidgetKit, plan
  status rows of plans/261124-1415-m4-vocab/plan.md later). If p08 merges first, merge main into your branch and
  resolve; you own conflicts on your side.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first if needed. Then in the main checkout: `git merge --no-ff vocab-ingest-book`; mark
  phase 6 "Completed" in plan.md's phases table and in the phase file; rerun `cargo test --workspace`,
  `cargo clippy --workspace -- -D warnings` and `cd apps/macos/OSWidgetKit && swift test` on main;
  `git worktree remove` the worktree and `git branch -d vocab-ingest-book`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-06 status, your
  report at plans/261124-1415-m4-vocab/reports/p06-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No deploy, no Supabase/Cloudflare, no real Worker calls, no publish token, no GitHub, no push. Network: the one
  book download above and read-only GETs to api.dictionaryapi.dev for at most 50 words.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start (fake servers included).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, real-book dry-run numbers (or "Gutenberg down"), merge commit SHA, status commit SHA, test counts on main
after merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
