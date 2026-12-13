# Brief: m4-vocab-p08-cook

You are session "m4-vocab-p08-cook". Your only job: implement phase 8 of the vocabulary plan (full `vocab` card and
pronunciation in the app) with `/ak-cook` on your own branch and worktree. You do NOT merge to main. The supervisor
is session "supervisor-project". A review session will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md and plans/261124-1415-m4-vocab/phase-08-the-tu-vung-va-phat-am.md;
  docs/architecture.md §3.2 (vocab body) and §6 "Phát âm"; docs/prd.md FR-24..FR-27; the code the phase file names.
- State: main is at 8c87cce. The widget's phase 4 is merged (d5569ca): `CompactCardView.variant(for:)` in
  OSWidgetKit/Sources/OSWidgetKit/Cards/Compact/CompactCardView.swift is an exhaustive switch with no default. So,
  as the phase file says, adding `ItemContent.vocab` needs exactly one line `case .vocab: .fallback` there; the
  compact vocab view itself is a later phase. `cargo test --workspace` 151 passed; `swift test` 158 passed.
- Operator answers (2026-11-24 14:24, ledger file, each verbatim "A"): D7 vocab items use priority normal; D8 vocab
  ttl 86400 s. (Both are server-side settings; they matter here only for fixtures.)
- Running in parallel: m3-widget-p03-review (merging branch widget-reload-policy: App/Widget/WidgetReloader.swift,
  OSWidgetKit/Sources/OSWidgetKit/Widget/WidgetReloadPolicy.swift + tests, scripts/widget-reload-count.sh) and
  m4-vocab-p06-cook (crates/cli). Do not touch those files. main will move under you (the p03 merge): merge or
  rebase main into your branch before your final test run; you own conflicts on your side.
  The plan's file-ownership table is binding; if you need a file another phase owns, stop and SendMessage the
  supervisor.

Work
1. Create branch `vocab-card-pronunciation` from main in a worktree at
   /Users/onedayin20902/personal/os-widget-wt/vocab-card-pronunciation.
2. Implement every step of phase-08-the-tu-vung-va-phat-am.md, with the tests it names. Each behaviour change has a
   test that fails before it. Separate commits per logical step.
3. Out of scope: every other phase (compact vocab view in the widget, server, acceptance, docs); signing,
   `-allowProvisioningUpdates`, installing to /Applications, running the installed app, the group container
   22LZWPB3XL.os-widget. Playing real audio from a URL in tests: no; inject the player as the phase file says.

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes, count ≥ 158 plus your new tests.
- `cargo test --workspace` still passes (≥ 151).
- The phase file's own validation list, including unsigned `xcodebuild ... CODE_SIGNING_ALLOWED=NO build` with
  derivedDataPath outside the repo.
- `git grep -n "import WidgetKit" apps/macos/OSWidgetKit` is empty.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree, branch `vocab-card-pronunciation`, only the files the plan assigns to phase 8 (incl. the
  one `case .vocab` line in CompactCardView.swift), plus your report at plans/261124-1415-m4-vocab/reports/p08-cook.md
  (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no Apple account actions.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add` explicit
  paths only.
- Stop every process you start (no leftover xcodebuild or swift-build: `pgrep -fl "xcodebuild|swift-build"`).
  Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, test counts (swift, cargo), xcodebuild result, deviations from the phase file and why, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
