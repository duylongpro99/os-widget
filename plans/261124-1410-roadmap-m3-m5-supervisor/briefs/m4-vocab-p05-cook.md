# Brief: m4-vocab-p05-cook

You are session "m4-vocab-p05-cook". Your only job: implement phase 5 of the vocabulary plan (CLI `ingest words` from the dictionary API)
with `/ak-cook` on your own branch and worktree. You do NOT merge to main. The supervisor is session
"supervisor-project". A review session will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md and plans/261124-1415-m4-vocab/phase-05-cli-ingest-tu-api.md;
  docs/architecture.md §3, §4.2, §4.4; crates/cli/**; crates/envelope/** (new `parse_vocab`/`check_vocab`);
  plans/261124-1415-m4-vocab/reports/api-coverage.md and reports/api-samples/.
- State: main is at bd14774. Envelope vocab checks merged (c08718c): ipa and pos must be non-blank, word single-line;
  use `check_vocab` so words the API cannot complete (no IPA or no pos) are skipped. `cargo test --workspace` 105
  passed; `swift test` 127 passed.
- The worker endpoint `POST /vocab/words` (phase 4) is not built yet: implement the client against the contract in
  the plan exactly, and test it with a local fake server as the phase file says.
- Operator decisions (2026-11-24 14:24, ledger file, each "A"): D5 rotate when exhausted; D6 first book
  "Pride and Prejudice" #1342 max 50 words + the 17 complete sample words; D7 vocab priority normal; D8 vocab ttl
  86400 s. Supervisor decisions: cron */5 calling one RPC vocab_tick; random pick order; re-ingest overwrites entry
  and origin, keeps added_at/sent_at and old context when the new one has none.
- Running in parallel: m3-widget-p02-review (apps/macos only). Do not touch apps/. Phase 6 (`ingest book`) will
  extend crates/cli/src/ingest/mod.rs after you: keep the module layout the phase file gives.

Work
1. Create branch `vocab-ingest-words` from main in a worktree at
   /Users/onedayin20902/personal/os-widget-wt/vocab-ingest-words.
2. Implement every step of the phase file with the tests it names. Each behaviour change has a test that fails
   before it. Separate commits per logical step.
3. Out of scope: every other phase (book ingest is phase 6); any change to crates/worker, crates/envelope,
   supabase/, apps/; deploy; any call to the real Worker.

Checks
- `cargo test -p cli` and `cargo test --workspace` pass (count ≥ 105 plus your new tests); tests use fixtures, no network.
- `cargo clippy --workspace -- -D warnings` clean.
- Manual: `os-widget ingest words --dry-run <file with serendipity, candid, resilient, wandered, benevolent>` prints
  4 bodies and skips the word without IPA (this is the only live network use allowed: read-only GETs to
  api.dictionaryapi.dev, a handful of words).
- The phase file's own validation list.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree and branch `vocab-ingest-words`, only the files the plan assigns to phase 5, plus
  your report at plans/261124-1415-m4-vocab/reports/p05-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no real Worker calls, no publish token use.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add`
  explicit paths only.
- Stop every process you start. Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, test counts, the dry-run output summary, CLI flags added, deviations from the phase file and why, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
