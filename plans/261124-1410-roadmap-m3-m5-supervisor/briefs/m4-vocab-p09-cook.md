# Brief: m4-vocab-p09-cook

You are session "m4-vocab-p09-cook". Your only job: implement phase 9 of the vocabulary plan (compact `vocab` layout in
the widget) with `/ak-cook` on your own branch and worktree. You do NOT merge to main. The supervisor
is session "supervisor-project". A review session will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md and plans/261124-1415-m4-vocab/phase-09-bo-cuc-rut-gon-widget.md;
  docs/architecture.md §3.2 (vocab body) and §6 "Phát âm"; docs/prd.md FR-24..FR-27; the code the phase file names.
- State: main is at 641deb2. Widget phases 1–5 merged (compact cards d5569ca, reload policy e848349, row actions
  5ef2f16). Vocab phase 8 merged (2d1be85): VocabContent, ItemContent.vocab, VocabCardView, Pronunciation,
  CardClickGate; today `CompactCardView.variant(for:)` maps `.vocab` to `.fallback` and `detail(for:)` has
  `case .vocab, .unknown:` — this phase replaces both with the real compact vocab view. Large size keeps a taller lead
  row (WidgetSize.large.leadRowLines) for it. No pronounce button in the widget (architecture §6).
  `cargo test --workspace` 187 passed; `swift test` 184 passed.
- Widget review note: medium size fits exactly 3 rows; a two-line lead detail compresses. Keep the compact vocab
  view within the row line counts WidgetSize gives.
- Running in parallel: none. The plan's file-ownership table is binding; if you need a file another phase owns,
  stop and SendMessage the supervisor.

Work
1. Create branch `vocab-widget-compact` from main in a worktree at
   /Users/onedayin20902/personal/os-widget-wt/vocab-widget-compact.
2. Implement every step of phase-09-bo-cuc-rut-gon-widget.md, with the tests it names. Each behaviour change has a
   test that fails before it. Separate commits per logical step.
3. Out of scope: every other phase (server, acceptance, docs), any pronounce control in the widget; signing,
   `-allowProvisioningUpdates`, installing to /Applications, running the installed app, the group container
   22LZWPB3XL.os-widget. 

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes, count ≥ 184 plus your new tests.
- `cargo test --workspace` still passes (≥ 187).
- The phase file's own validation list, including unsigned `xcodebuild ... CODE_SIGNING_ALLOWED=NO build` with
  derivedDataPath outside the repo.
- `git grep -n "import WidgetKit" apps/macos/OSWidgetKit` is empty.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree, branch `vocab-widget-compact`, only the files the plan assigns to phase 9, plus your report at plans/261124-1415-m4-vocab/reports/p09-cook.md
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
