# Brief: m3-widget-p05-cook

You are session "m3-widget-p05-cook". Your only job: implement phase 5 of the widget plan with `/ak-cook` on your own branch
and worktree. You do NOT merge to main. The supervisor is session "supervisor-project". A review session will review
your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md and plans/261124-1415-m3-widget/phase-05-nut-da-doc-xoa-va-nhan-thao-tac.md; docs/architecture.md §6;
  the code the phase file names.
- State: main is at 934c66c. Phases 1–4 merged: 06eaf26 (extension target, WidgetWiring with InboxWatcher stub),
  1b4be10 (StoreReader, WidgetSnapshot, WidgetAction, ActionInbox, ItemStore.drain, Log.widget), d5569ca (compact
  cards, ItemsProvider with inbox overlay, ItemsWidgetView, ItemRow, empty ItemRowActions), e848349 (WidgetReloadPolicy,
  WidgetReloader, scripts/widget-reload-count.sh). `cargo test --workspace` 151 passed; `swift test` 168 passed.
  Read the merged code before you start.
- Supervisor decision (14:3x): a snapshot that differs only in the unread count (an item outside the visible rows was
  read) is a real content change and triggers a reload.
- Supervisor decisions on the plan's design questions (2026-11-24 14:3x, final for this phase):
  Q2 medium shows 3 items, large 6 (first row taller), unread count at the top; Q3 show read items dimmed;
  Q4 always show the check mark (unread rows only) and the trash icon; Q5 tapping the row body does nothing in M3.
- Operator answers (2026-11-24 14:24, ledger file, each verbatim "A"): D9 reload threshold = in 24 h at most 40 app
  reload requests, no two less than 5 s apart, at least 95% followed by a timeline within 5 s; D10 reinstalling
  OSWidget before 2026-11-30 is allowed (phase 6 only); D11 M3 closes only after the full 24 h count.
- Experiment A day-8 check is 2026-11-30; operator decision 2026-11-23 22:35: "chúng ta không thể chời tới ngày
  30/11 để tiếp tục, để note lại đó đến ngày sẽ kiểm tra lại, cứ move on". Build on the "A đạt" branch.
- Running in parallel: m4-vocab-p08-cook on branch vocab-card-pronunciation (OSWidgetKit Model/Item.swift,
  VocabContent.swift, Cards/CardView.swift, VocabCardView.swift, Pronunciation.swift, CardPreviews.swift, one line in
  Cards/Compact/CompactCardView.swift, tests and fixture items.json) and m4-vocab-p06-cook (crates/cli). Do not touch
  those files. The plan's file-ownership table is binding; if you need a file another phase owns, stop and
  SendMessage the supervisor.
- Known risk (accepted 14:3x): whether `Button(intent:)` runs the intent inside the macOS widget extension is only
  proven on the real desktop in phase 6. Write the code so that check is easy (the widget.intent notice log line).

Work
1. Create branch `widget-row-actions` from main in a worktree at /Users/onedayin20902/personal/os-widget-wt/widget-row-actions.
2. Implement every step of phase-05-nut-da-doc-xoa-va-nhan-thao-tac.md, with the tests it names. Separate commits per logical step.
3. Out of scope: every other phase; signing, `-allowProvisioningUpdates`, installing to /Applications, running the
   installed app, touching WidgetProbe or the group container 22LZWPB3XL.os-widget (phase 6 does that).

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes, count ≥ 168 plus your new tests.
- `cargo test --workspace` still passes (151).
- The phase file's own validation list, including unsigned `xcodebuild ... CODE_SIGNING_ALLOWED=NO build` with
  derivedDataPath outside the repo.
- `git grep -n "import WidgetKit" apps/macos/OSWidgetKit` is empty.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree, branch `widget-row-actions`, only the files the plan assigns to phase 5, plus your report at
  plans/261124-1415-m3-widget/reports/p05-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no Apple account actions.
- Conventional commits ending with:
  your own session's Co-Authored-By attribution line (the model you run on).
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
