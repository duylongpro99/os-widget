# Brief: m4-vocab-p02-cook

You are session "m4-vocab-p02-cook". Your only job: implement phase 2 of the vocabulary plan (migration for
`vocab_words`, `settings`, `vocab_upsert`, `vocab_tick`, plus pgTAP tests on a LOCAL Supabase) with `/ak-cook` on your
own branch and worktree. You do NOT merge to main. The supervisor is session "supervisor-project". A review session
will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md (incl. "Operator answers" and the supervisor decisions table) and
  plans/261124-1415-m4-vocab/phase-02-schema-va-ham-gui-tu.md; docs/architecture.md §4.4 and §8; the existing
  migrations under supabase/migrations/ (items/events trigger, access/realtime/cleanup pattern); crates/envelope
  src/vocab.rs (the vocab body the server stores); plans/261124-1415-m4-vocab/phase-04-worker-nap-tu-va-cron.md (the
  next phase calls your two functions: keep their signatures exactly as the phase file gives).
- State: main is at 641deb2. `cargo test --workspace` 187 passed; `swift test` 184 passed. Docker Desktop is running
  again (operator D13 "xong", 2026-11-24 15:0x; `docker info` answers 29.7.2). Supabase CLI 2.122.0 at
  /opt/homebrew/bin/supabase.
- Operator answers (2026-11-24 14:24, ledger file, each verbatim "A"): D5 when every word was sent, rotate (clear
  sent_at of all words and continue, not resending the word just sent); D7 vocab item priority normal; D8 vocab item
  ttl 86400 s. These are the `settings` defaults.
- Supervisor decisions (2026-11-24 14:2x): cron = Worker Cron Trigger `*/5` calling one RPC `vocab_tick` (all
  choices in SQL); pick unsent words at random; re-ingest overwrites entry and origin, keeps added_at and sent_at,
  and keeps the old context when the new entry has none.
- Running in parallel: m4-vocab-p09-cook (apps/macos/OSWidgetKit widget compact view). Disjoint files.

Work
1. Create branch `vocab-schema` from main in a worktree at /Users/onedayin20902/personal/os-widget-wt/vocab-schema.
2. Implement every step of the phase file with the pgTAP tests it names; each behaviour (interval not yet due, due
   and picks one unsent word, inserts exactly one item with the right priority/ttl/body and its item.created event,
   exhaustion rotate vs stop, upsert overwrite rules incl. context kept, permissions revoked for anon/authenticated)
   has a test. Separate commits per logical step.
3. Run the local stack only: `supabase start` (or `supabase db start`) from the worktree, `supabase db reset` against
   the LOCAL database to apply all migrations, `supabase test db`. If a local stack for this repo is already
   running, reuse it; do not start a second one on other ports. Stop it with `supabase stop` when done (and note in
   the report if it was already running before you).
4. Out of scope: every other phase; `supabase db push`, `supabase link`, any command with `--linked` or
   `--db-url` pointing at a remote database, any change to the live Supabase project or Cloudflare; crates/**; apps/**.

Checks
- `supabase test db` passes on a fresh `supabase db reset` (all pgTAP tests, count in the report).
- Existing migrations still apply unchanged (reset succeeds from zero).
- `cargo test --workspace` still passes (≥ 187) — no Rust change expected.
- The phase file's own validation list. Report the time `vocab_tick` takes on the local DB (EXPLAIN ANALYZE or
  timing over e.g. 1 000 words) as input for the CPU question of the deploy phase.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree and branch `vocab-schema`, only the files the plan assigns to phase 2, plus your report
  at plans/261124-1415-m4-vocab/reports/p02-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- Never touch the live database: no remote credentials, no `.env` with live values, no push. Local Docker volumes of
  this repo's Supabase stack may be reset; nothing else in Docker (other containers, images, volumes) may be
  removed or changed.
- No GitHub, no deploy, no Apple account actions.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names, migration names, commits or branch names.
  `git add` explicit paths only.
- Stop every process and container you start. Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, pgTAP and cargo counts, vocab_tick timing, deviations from the phase file and why, whether you stopped the
local stack, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
