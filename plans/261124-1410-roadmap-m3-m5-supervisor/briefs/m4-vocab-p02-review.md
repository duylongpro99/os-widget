# Brief: m4-vocab-p02-review

You are session "m4-vocab-p02-review". Your only job: review branch `vocab-schema` (phase 2 of the vocabulary plan:
migration with `vocab_words`, `settings`, `vocab_upsert`, `vocab_tick`, and pgTAP tests) with `/ak-code-review`, fix
small findings on the branch, merge it into main with `--no-ff`, mark phase 2 done in the plan, remove the worktree
and branch, and report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md (operator answers, supervisor decisions),
  plans/261124-1415-m4-vocab/phase-02-schema-va-ham-gui-tu.md, phase-04-worker-nap-tu-va-cron.md (the caller),
  phase-07-deploy-va-nghiem-thu-server.md (how it goes live), the cook report on the branch
  (plans/261124-1415-m4-vocab/reports/p02-cook.md), docs/architecture.md §4.4 and §8, existing supabase/migrations/**.
- Branch: `vocab-schema`, head a8fa9c7, worktree /Users/onedayin20902/personal/os-widget-wt/vocab-schema, based on
  main 641deb2 (main has moved: widget/kit changes only). Commits: 199ac65 migration, b728037 69 pgTAP tests, a8fa9c7
  report. Cook reports: `supabase db reset` from zero applies 3 migrations, `supabase test db` 69 pass 3/3 runs,
  cargo 187; vocab_tick on 1 000 words 0.6–2.3 ms, rotate 6.3 ms.
- Operator answers (2026-11-24 14:24, "A"): D5 rotate when exhausted (not resending the word just sent); D7 priority
  normal; D8 ttl 86400 s. Supervisor decisions (14:2x): one RPC per cron run; random pick; re-ingest overwrites
  entry/origin, keeps added_at/sent_at and old context when the new has none.
- Supervisor decisions on cook deviations (2026-11-24 15:0x), accepted: `for update` under the advisory lock instead
  of `skip locked` (skip locked could see "no words" during an ingest and rotate wrongly); a "duplicate" status when
  the per-minute dedupe_key collides (one-word table rotating twice in a minute); every result carries `warnings`.
- Check especially: the migration is safe to push onto the LIVE project later (additive only, no change to existing
  tables/policies other than what the phase says, idempotent defaults, `revoke` pattern of the earlier migration,
  RLS on with no policies, `execute` only for service_role, `security definer` functions pin `search_path`);
  vocab_tick does all its work in one call and cannot send two items for one due tick; rotate never resends the word
  just sent; the item it inserts matches the vocab body the client decodes (crates/envelope/src/vocab.rs,
  apps/macos/OSWidgetKit/Sources/OSWidgetKit/Model/VocabContent.swift) including priority and ttl from settings;
  tests are deterministic (random pick tested without flakiness).
- Tests are real: one quick mutation (e.g. drop the "not the word just sent" condition in rotate) and confirm a
  pgTAP test fails, then revert.
- Local stack only: `supabase db start`/`supabase db reset`/`supabase test db`, then `supabase stop`. Never
  `db push`, `link`, `--linked`, `--db-url` to a remote. Do not remove Docker images or other containers.
- Running in parallel: m4-vocab-p04-cook (crates/worker, branch vocab-worker-cron; it reads your branch for the
  function signatures) and m3-widget-p06-run (installed app, scripts/acceptance-widget.sh). Disjoint files. If you
  must change a function signature or result field, SendMessage supervisor-project first (p04 depends on it).

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first if needed. Then in the main checkout: `git merge --no-ff vocab-schema`; mark
  phase 2 "Completed" in plan.md's phases table and in the phase file; rerun `cargo test --workspace` (≥187),
  `cd apps/macos/OSWidgetKit && swift test` (≥188) and `supabase test db` on a fresh local reset from main;
  `git worktree remove` the worktree and `git branch -d vocab-schema`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-02 status, your
  report at plans/261124-1415-m4-vocab/reports/p02-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No live database, no deploy, no Cloudflare, no GitHub, no push. No credentials.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names, migration names or commit messages.
  `git add` explicit paths.
- Stop every process and container you start.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, merge commit SHA, status commit SHA, test counts on main after merge (cargo, swift, pgTAP), local stack
stopped, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
