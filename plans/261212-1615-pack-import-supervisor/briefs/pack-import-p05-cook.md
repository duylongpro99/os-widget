# Brief: pack-import-p05-cook

You are session "pack-import-p05-cook". Your only job: implement phase 5 (app rendering of item kinds) of the pack import plan with /ak-cook, on your own branch and worktree. You do NOT merge to main.
The supervisor is session "Enrichment pipeline roadmap supervisor". A later session, "pack-import-p05-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese (code, comments and commits in English).
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-05-app-item-kinds.md; phase-01 rule table and docs/pack-import-format.md (phase 1 is merged); crates/envelope/src/vocab.rs (the rule you mirror: `kind` defaults to `word`, absent from the body when it is `word`; `ipa`/`pos` required non-blank only for `word`); the Swift files the phase names; the fixtures crates/envelope/tests/fixtures/pack-import/valid/*.json (long-text.json holds a 200-character title).
- State: main is at b0d1ee5 (phase 1 merged as dafb832). `swift test` in apps/macos/OSWidgetKit passes 502 tests in 45 suites; cargo 237.
- Supervisor decisions (not open):
  1. Kind labels follow the app's existing per-language label set (`vocab.language.labels`, see VocabCardView.swift:50-51): add phrase, idiom and collocation labels for every language the app supports there (Vietnamese: `cụm từ`, `thành ngữ`, `kết hợp từ`; English: `phrase`, `idiom`, `collocation`), not a hard-coded Vietnamese string.
  2. Phase step 5 ("build and run the app; screenshot") is changed: do NOT launch any build of the app or widget. A build run from a scratch folder shares the real App Group store with the installed app and re-registers Login Items to the scratch path (setup guide, login.migrate). Verify with unit and snapshot tests, Debug builds, and offscreen renders of the idiom card in the popup, each widget size and the detail view (save PNGs in your report folder, plans/reports/, and reference them). The on-device screenshot moves to the live acceptance phase, which installs the app.
  3. The app server-side summary for an idiom now falls back to the kind: the SQL session makes `vocab_tick` write `(idiom) <definition>` when `pos` is missing. The app must not depend on the summary for the label.
- Running in parallel: "pack-import-p02-cook" on supabase/** only. Do not touch supabase/** or crates/**.
- Other sessions share this machine, also ones you do not know about. Heavy commands take turns: see Checks.

Work
1. Create branch `app-vocab-item-kinds` and worktree /Users/onedayin20902/personal/os-widget-worktrees/app-vocab-item-kinds from main b0d1ee5. Work only there.
2. Phase 5 tasks 1–4 as the phase file says, with the decisions above. Task 3: check the 200-character title in the popup, every widget size and the detail view; set line limits so nothing overflows.
3. Tests: decode an idiom without `ipa`/`pos`; a word without `ipa` still returns nil; an unknown kind decodes as word (so it then needs ipa/pos); body without `kind` decodes as word (old bodies); snapshots or offscreen-render tests for an idiom card in each widget size.
4. Debug build of the app and widget (command below) must succeed.
5. Commit in small conventional commits.
6. Out of scope: SQL, Worker, CLI, docs/architecture.md, installing the app into /Applications.

Checks
- Full suite: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` from your worktree, started with `run_in_background`.
- Build: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates build'` from your worktree, with `run_in_background`. If codesign shows a keychain password dialog, do not answer it; tell the supervisor which pane.
- Run every heavy command only this way: it waits while another session's heavy run is going, for up to 30 minutes. A single `swift test --filter <Suite>` may run without the lock.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop; do not work around it. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in code, comments, test names, commit messages or the branch name.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope (worktree only): apps/macos/** (no generated OSWidget.xcodeproj changes committed if it is untracked/generated), your report and its PNGs under plans/reports/. Do not touch: supabase/**, crates/**, docs/**, other plans, the main checkout, /Applications, the installed app, its App Group container, Login Items.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only. Never merge to main; leave the branch and worktree for review.
- No GitHub, no push. Stop every process you start (`pgrep -fl OSWidget` shows nothing you started).
- Secrets: none. Never open a `.env*` file; never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/cook-261212-app-vocab-item-kinds.md (in your worktree, committed on your branch) in Vietnamese.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and commits; files changed; swift test count (against 502) and build result; file:line of the decoder rule, the kind labels and the IPA-row hiding; the render PNG paths; deviations and questions. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
