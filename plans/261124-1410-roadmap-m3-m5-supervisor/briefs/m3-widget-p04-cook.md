# Brief: m3-widget-p04-cook

You are session "m3-widget-p04-cook". Your only job: implement phase 4 of the widget plan with `/ak-cook` on your own branch
and worktree. You do NOT merge to main. The supervisor is session "supervisor-project". A review session will review
your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md and plans/261124-1415-m3-widget/phase-04-giao-dien-widget-va-bo-cuc-rut-gon.md; docs/architecture.md §6;
  the code the phase file names.
- State: main is at 8e229c3. Phase 1 merged (06eaf26: extension target OSWidgetWidget, WidgetWiring with
  `WidgetReloader(env:).start()` and `InboxWatcher(env:).start()` stubs, placeholder widget types) and phase 2 merged
  (1b4be10: StoreFile, StoreReader.read(location:), WidgetSnapshot.make, WidgetAction, ActionInbox, ItemStore.drain,
  Log.widget). `cargo test --workspace` 105 passed; `swift test` 149 passed. Read the merged code before you start.
- Supervisor decision (15:1x): a snapshot that differs only in the unread count (an item outside the visible rows was
  read) is a real content change and triggers a reload.
- Supervisor decisions on the plan's design questions (2026-11-24 14:3x, final for this phase):
  Q2 medium shows 3 items, large 6 (first row taller), unread count at the top; Q3 show read items dimmed;
  Q4 always show the check mark (unread rows only) and the trash icon; Q5 tapping the row body does nothing in M3.
- Operator answers (2026-11-24 14:24, ledger file, each verbatim "A"): D9 reload threshold = in 24 h at most 40 app
  reload requests, no two less than 5 s apart, at least 95% followed by a timeline within 5 s; D10 reinstalling
  OSWidget before 2026-11-30 is allowed (phase 6 only); D11 M3 closes only after the full 24 h count.
- Experiment A day-8 check is 2026-11-30; operator decision 2026-11-23 22:35: "chúng ta không thể chời tới ngày
  30/11 để tiếp tục, để note lại đó đến ngày sẽ kiểm tra lại, cứ move on". Build on the "A đạt" branch.
- Running in parallel: m3-widget-p03-cook on branch widget-reload-policy (App/Widget/WidgetReloader.swift, WidgetReloadPolicy.swift and its tests, scripts/widget-reload-count.sh, plan.md answers), and m4-vocab-p05-cook (crates/cli). Do not touch those files.
  The plan's file-ownership table is binding; if you need a
  file another phase owns, stop and SendMessage the supervisor.

Work
1. Create branch `widget-items-ui` from main in a worktree at /Users/onedayin20902/personal/os-widget-wt/widget-items-ui.
2. Implement every step of phase-04-giao-dien-widget-va-bo-cuc-rut-gon.md, with the tests it names. Separate commits per logical step.
3. You may also change the log level of the `store.reader_failed reason=missing` line in
   OSWidgetKit/Sources/OSWidgetKit/Store/StoreReader.swift from error to notice (review follow-up; a missing store
   before first sync is normal). Nothing else in that file.
4. Keep `CompactCardView.variant(for:)` an exhaustive switch with no default branch: the vocabulary plan adds
   `case .vocab` there later.
5. Out of scope: every other phase; signing, `-allowProvisioningUpdates`, installing to /Applications, running the
   installed app, touching WidgetProbe or the group container 22LZWPB3XL.os-widget (phase 6 does that).

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes, count ≥ 149 plus your new tests.
- `cargo test --workspace` still passes (105).
- The phase file's own validation list, including unsigned `xcodebuild ... CODE_SIGNING_ALLOWED=NO build` with
  derivedDataPath outside the repo.
- `git grep -n "import WidgetKit" apps/macos/OSWidgetKit` is empty.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree, branch `widget-items-ui`, only the files the plan assigns to phase 4, the one log-level line in StoreReader.swift, plus your report at
  plans/261124-1415-m3-widget/reports/p04-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no Apple account actions.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add`
  explicit paths only.
- Stop every process you start (no leftover xcodebuild or swift-build: `pgrep -fl "xcodebuild|swift-build"`).
  Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, test counts (swift, cargo), xcodebuild result, deviations from the phase file and why, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
