# Brief: m4-vocab-p04-cook

You are session "m4-vocab-p04-cook". Your only job: implement phase 4 of the vocabulary plan (Worker `POST /vocab/words` and the Cron Trigger) 
with `/ak-cook` on your own branch and worktree. You do NOT merge to main. The supervisor is session
"supervisor-project". A review session will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md and plans/261124-1415-m4-vocab/phase-04-worker-nap-tu-va-cron.md;
  docs/architecture.md §3, §4.2, §4.4; crates/worker/**, crates/cli/src/ingest/mod.rs (the caller), crates/envelope/src/vocab.rs;
  scripts/acceptance-server.sh (must keep passing after deploy).
- State: main is at aa527fc (or later). `cargo test --workspace` 187 passed; `swift test` 188. The envelope vocab
  checks are merged (c08718c: `envelope::parse_vocab`, `check_vocab`); the CLI posts batches to `POST /vocab/words`
  (crates/cli/src/ingest/mod.rs shows the exact request body and the responses it expects: keep them compatible).
- The SQL side is on branch `vocab-schema` (head a8fa9c7, in review by m4-vocab-p02-review, not merged yet):
  `vocab_upsert(text, jsonb) → integer` and `vocab_tick() → jsonb` with fields status (sent, not_due, empty, stop,
  disabled, duplicate), word, warnings. Read it with `git show vocab-schema:supabase/migrations/20261124000000_vocab.sql`;
  do not edit that branch. If the review changes a signature, the supervisor tells you.
- Supervisor decisions (2026-11-24 14:2x): cron is a Worker Cron Trigger `*/5 * * * *` that calls exactly one RPC
  `vocab_tick` (CPU budget 10 ms on the free plan; cold Rust isolate 16–21 ms, architecture §8), and does nothing
  else heavy; log one line `vocab.tick status=<status>` without the word.
- Running in parallel: m4-vocab-p02-review (supabase/, branch vocab-schema) and m3-widget-p06-run (apps/macos
  installed app, scripts/acceptance-widget.sh). Do not touch those files.

Work
1. Create branch `vocab-worker-cron` from main in a worktree at
   /Users/onedayin20902/personal/os-widget-wt/vocab-worker-cron.
2. Implement every step of the phase file with the tests it names. Each behaviour change has a test that fails
   before it. Separate commits per logical step.
3. Out of scope: every other phase (deploy, wrangler secrets, live checks are phase 7); any change to crates/cli,
   crates/envelope, supabase/, apps/; `wrangler deploy`, `wrangler secret`, any call to the real Worker or Supabase.

Checks
- `cargo test -p worker` and `cargo test --workspace` pass (count ≥ 187 plus your new tests); tests use fakes, no network.
- `cargo clippy --workspace -- -D warnings` clean.
- The Worker still builds for wasm the way the repo builds it (see crates/worker README/scripts or wrangler.toml
  build command); report the bundle size and gzip size it prints. `wrangler dev --local` with a fake or local
  Supabase is allowed but optional; no remote.
- The phase file's own validation list.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree and branch `vocab-worker-cron`, only the files the plan assigns to phase 4, plus
  your report at plans/261124-1415-m4-vocab/reports/p04-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no real Worker calls, no publish token use.
- Conventional commits ending with:
  Co-Authored-By: <your own session's attribution line, naming the model you run on>
  No plan, phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add`
  explicit paths only.
- Stop every process you start. Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, test counts, the routes and status codes added, bundle size, how the scheduled handler is tested, deviations from the phase file and why, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
