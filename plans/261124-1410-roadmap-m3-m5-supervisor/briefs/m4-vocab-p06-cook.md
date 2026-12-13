# Brief: m4-vocab-p06-cook

You are session "m4-vocab-p06-cook". Your only job: implement phase 6 of the vocabulary plan (CLI `ingest book` from a .txt book)
with `/ak-cook` on your own branch and worktree. You do NOT merge to main. The supervisor is session
"supervisor-project". A review session will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md and plans/261124-1415-m4-vocab/phase-06-cli-ingest-tu-sach.md;
  docs/architecture.md §3, §4.2, §4.4; crates/cli/**; crates/envelope/** (new `parse_vocab`/`check_vocab`);
  plans/261124-1415-m4-vocab/reports/api-coverage.md and reports/api-samples/.
- State: main is at a727d85. `ingest words` merged (e0ade92): crates/cli/src/ingest/{mod.rs,dictionary.rs},
  Dictionary::lookup, map_entry, batch POST to /vocab/words. `cargo test --workspace` 151 passed; `swift test` 149.
- Review nits on ingest/mod.rs that you fix here because you edit that file (2026-11-24 15:4x, supervisor):
  (a) interpret_batch_response/post_batch repeat the 400/401/403/5xx mapping of interpret_response/send in main.rs:
      share one helper; (b) "ok <word>" is printed before the batch is sent, so a failed batch leaves words reported
      "ok" that were not stored: print "ok" only after the batch that holds the word succeeds. Each with a test that
      fails before the change.
- Operator answer D6 (2026-11-24 14:24, "A"): the first book is Project Gutenberg "Pride and Prejudice" (#1342),
  UTF-8 .txt kept outside the repo, at most 50 words. Use a small hand-written fixture in tests; you may download the
  real book once into your scratchpad (not the repo) for the manual --dry-run check.
- Operator decisions (2026-11-24 14:24, ledger file, each "A"): D5 rotate when exhausted; D6 first book
  "Pride and Prejudice" #1342 max 50 words + the 17 complete sample words; D7 vocab priority normal; D8 vocab ttl
  86400 s. Supervisor decisions: cron */5 calling one RPC vocab_tick; random pick order; re-ingest overwrites entry
  and origin, keeps added_at/sent_at and old context when the new one has none.
- Running in parallel: m3-widget-p03-review and m3-widget-p04-cook (apps/macos, scripts/widget-reload-count.sh,
  plans/261124-1415-m3-widget/). Do not touch apps/.

Work
1. Create branch `vocab-ingest-book` from main in a worktree at
   /Users/onedayin20902/personal/os-widget-wt/vocab-ingest-book.
2. Implement every step of the phase file with the tests it names. Each behaviour change has a test that fails
   before it. Separate commits per logical step.
3. Out of scope: every other phase (deploy and live ingest are phase 7); any change to crates/worker, crates/envelope,
   supabase/, apps/; deploy; any call to the real Worker.

Checks
- `cargo test -p cli` and `cargo test --workspace` pass (count ≥ 151 plus your new tests); tests use fixtures, no network.
- `cargo clippy --workspace -- -D warnings` clean.
- Manual: `os-widget ingest book --dry-run <Pride and Prejudice .txt in your scratchpad>` (or the flags the phase
  file gives) prints at most 50 bodies, each with a context sentence from the book; record the counts. The only
  network use allowed: the one book download (gutenberg.org #1342) and read-only GETs to api.dictionaryapi.dev for
  those words.
- The phase file's own validation list.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree and branch `vocab-ingest-book`, only the files the plan assigns to phase 6, plus
  your report at plans/261124-1415-m4-vocab/reports/p06-cook.md (on your branch).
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
claim, test counts, the dry-run output summary (words found, stored, skipped by reason), CLI flags added, the nit fixes, deviations from the phase file and why, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
