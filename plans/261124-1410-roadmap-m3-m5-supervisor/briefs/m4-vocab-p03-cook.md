# Brief: m4-vocab-p03-cook

You are session "m4-vocab-p03-cook". Your only job: implement phase 3 of the vocabulary plan (envelope vocab
checks) with `/ak-cook` on your own branch and worktree. You do NOT merge to main. The supervisor is session
"supervisor-project". A review session will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md and plans/261124-1415-m4-vocab/phase-03-envelope-kiem-tu-vung.md;
  docs/architecture.md §3 (envelope, vocab body, URL rules) and §4.2; crates/envelope/**; the API samples in
  plans/261124-1415-m4-vocab/reports/api-samples/ if the phase file cites them.
- State: main is at e93a2d5. `cargo test --workspace` 92 passed; `swift test` in apps/macos/OSWidgetKit 127 passed.
- Operator decisions (2026-11-24 14:24, ledger file, each "A"): D5 rotate when exhausted; D6 first book
  "Pride and Prejudice" #1342 max 50 words + the 17 complete sample words; D7 vocab priority normal; D8 vocab ttl
  86400 s. Supervisor decisions: cron */5 calling one RPC vocab_tick; random pick order; re-ingest overwrites entry
  and origin, keeps added_at/sent_at and old context when the new one has none.
- Running in parallel: m3-widget-p01-cook and m3-widget-p02-cook (apps/macos only). Do not touch apps/.
  The worker and CLI (phases 4, 5) will consume your API later: keep public names exactly as the phase file states;
  if you must change one, say so in the report.

Work
1. Create branch `vocab-envelope-checks` from main in a worktree at
   /Users/onedayin20902/personal/os-widget-wt/vocab-envelope-checks.
2. Implement every step of the phase file with the tests it names. Each behaviour change has a test that fails
   before it. Separate commits per logical step.
3. Out of scope: every other phase; any change to crates/worker, crates/cli, supabase/, apps/; deploy.

Checks
- `cargo test -p envelope` and `cargo test --workspace` pass (count ≥ 92 plus your new tests).
- `cargo clippy --workspace -- -D warnings` if the repo used it before (check M1 reports); otherwise skip and say so.
- The phase file's own validation list.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree and branch `vocab-envelope-checks`, only the files the plan assigns to phase 3, plus
  your report at plans/261124-1415-m4-vocab/reports/p03-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no network calls.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add`
  explicit paths only.
- Stop every process you start. Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, test counts, public API added (names and signatures), deviations from the phase file and why, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
