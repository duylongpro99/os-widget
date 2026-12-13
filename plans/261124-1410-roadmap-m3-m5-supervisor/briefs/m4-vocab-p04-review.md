# Brief: m4-vocab-p04-review

You are session "m4-vocab-p04-review". Your only job: review branch `vocab-worker-cron` (phase 4 of the vocabulary
plan: Worker `POST /vocab/words` and the `*/5` Cron Trigger calling `vocab_tick`) with `/ak-code-review`, fix small
findings on the branch, merge it into main with `--no-ff`, mark phase 4 done in the plan, remove the worktree and
branch, and report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, phase-04-worker-nap-tu-va-cron.md, phase-07-deploy-va-nghiem-thu-server.md
  (how it goes live), the cook report on the branch (plans/261124-1415-m4-vocab/reports/p04-cook.md),
  docs/architecture.md §4.2, §4.4, §8, crates/worker/**, crates/cli/src/ingest/mod.rs (the client of the new route),
  supabase/migrations/20261124000000_vocab.sql (merged 4cc7ee8: vocab_upsert, vocab_tick), scripts/acceptance-server.sh.
- Branch: `vocab-worker-cron`, head e0bd440, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-worker-cron,
  based on main before the schema merge. Commits: 6873695 `supabase::rpc` for scalar-returning functions,
  9c45766 route + scheduled handler + tests, fe9e1f7 wrangler.toml `[triggers] crons = ["*/5 * * * *"]`, e0bd440
  report. Cook reports: cargo test --workspace 197 (worker 46), clippy clean, `worker-build --release` ok; pre-opt
  wasm 1.40 MiB / 385 KiB gzip.
- Supervisor decisions on cook deviations (2026-11-24 15:1x), accepted: crates/worker/src/supabase.rs edited (small
  rpc helper, outside the phase list); `word_field` builds `words[3].ipa` from the envelope error; the scheduled
  handler itself is not unit-testable outside the Workers runtime, its pure parts are; `wrangler dev
  --test-scheduled` and the local round trip move to the deploy phase; status values are logged as returned
  (incl. "exhausted").
- Check especially: the CLI's request body and its expected responses (crates/cli/src/ingest/mod.rs) match the route
  exactly (status codes, JSON fields, batch limit 50, error body) — run the CLI's fake-server tests and read both
  sides; the route needs the publish token and rejects the client token (403), like POST /items; a rejected batch
  writes nothing; the scheduled handler does one RPC and nothing else costly (CPU budget 10 ms, architecture §8),
  never panics, never logs the word; existing routes and `scripts/acceptance-server.sh` behaviour unchanged;
  `[triggers]` added without changing other wrangler.toml settings; no secret in wrangler.toml.
- Bundle size: measure the optimized output size (e.g. `ls -l`/`du` on the built wasm, or the size wrangler prints
  in a `wrangler deploy --dry-run --outdir <scratchpad>` if wrangler is available) and compare with the free plan
  limit; if you cannot, say so — the deploy phase measures it.
- Tests are real: one quick mutation (e.g. accept the client token on /vocab/words) and confirm a test fails, then
  revert.
- Running in parallel: m3-widget-p06-run (installed app, scripts/acceptance-widget.sh, branch widget-acceptance).
  Disjoint files.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first (main has the schema merge 4cc7ee8/ebf258f). Then in the main checkout:
  `git merge --no-ff vocab-worker-cron`; mark phase 4 "Completed" in plan.md's phases table and in the phase file;
  rerun `cargo test --workspace` (≥197), `cargo clippy --workspace -- -D warnings`, `cd apps/macos/OSWidgetKit &&
  swift test` (≥188); `git worktree remove` the worktree and `git branch -d vocab-worker-cron`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-04 status, your
  report at plans/261124-1415-m4-vocab/reports/p04-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No deploy (a `--dry-run` with local output is fine), no `wrangler secret`, no live Worker or Supabase calls, no
  credentials, no GitHub, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, CLI/route
contract match, bundle size, mutation result, merge commit SHA, status commit SHA, test counts on main after merge,
worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
