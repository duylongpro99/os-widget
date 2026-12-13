# Brief: m3-widget-p05-review

You are session "m3-widget-p05-review". Your only job: review branch `widget-row-actions` (phase 5 of the widget plan:
read and delete buttons, AppIntents writing to the action inbox, the app draining the inbox) with `/ak-code-review`,
fix small findings on the branch, merge it into main with `--no-ff`, mark phase 5 done in the plan, remove the
worktree and branch, and report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md ("Thiết kế ghi giữa hai tiến trình", ownership table),
  plans/261124-1415-m3-widget/phase-05-nut-da-doc-xoa-va-nhan-thao-tac.md, the cook report on the branch
  (plans/261124-1415-m3-widget/reports/p05-cook.md), and the merged code it builds on: OSWidgetKit Widget/ActionInbox,
  WidgetAction, Store/ItemStore.drain, App/Widget/WidgetWiring.swift, App/Widget/WidgetReloader.swift,
  Sync/Triggers.swift (QueueWatcher).
- Branch: `widget-row-actions`, head f37c2e8, worktree /Users/onedayin20902/personal/os-widget-wt/widget-row-actions,
  based on main 934c66c. Commits: 8f4e8bd intents + buttons, 326d275 InboxWatcher, f37c2e8 report. Cook reports:
  swift test 168, cargo 151, unsigned xcodebuild ok.
- Supervisor decisions on cook deviations (2026-11-24 14:5x), accepted: no new tests, because the three phase files
  live in the app and extension targets that `swift test` does not build and the phase file names none; one private
  helper shared by both intents. Compensate by reading: you must check by reading the code the cases a test would
  cover (below).
- Supervisor decisions M3 Q4–Q5 (14:3x): check mark only on unread rows, trash always; tapping the row body does
  nothing. Known accepted risk: whether `Button(intent:)` runs inside the macOS widget extension is proven only on
  the real desktop in phase 6 (the widget.intent notice log line is the check).
- Running in parallel: m4-vocab-p08-cook (OSWidgetKit Model/Item.swift, Cards/*, one line in Compact/CompactCardView.swift)
  and m4-vocab-p06-review (crates/cli). Disjoint files.

What to check
- Intent: writes exactly one WidgetAction via ActionInbox.submit (temp file + rename), never touches store.json, logs
  no item content beyond the id, failure path logs and rethrows; `openAppWhenRun = false`, `isDiscoverable = false`.
- InboxWatcher: drains once at start; the DispatchSource is retained and cancelled correctly (no leak, no file
  descriptor left open on stop/deinit); 200 ms coalescing really collapses a burst into one drain; the 60 s fallback
  timer; creating inbox/ when missing; main-thread vs background use of ItemStore matches how ItemStore is used
  elsewhere (no data race); no_container case logs once and watches nothing; a corrupt inbox file cannot make it spin.
- A drain that changes the store leads to one reload through WidgetReloader (coalesced ≥ 5 s) and one sync through
  QueueWatcher; nothing calls WidgetCenter from the extension.
- If a small, real behaviour of InboxWatcher (e.g. the coalescing) can be moved into OSWidgetKit and unit-tested
  without leaving the phase's spirit, you may do it as a fix commit; otherwise report it as a follow-up.
- On main after merge: `cd apps/macos/OSWidgetKit && swift test` (≥168), `cargo test --workspace` (≥151, more if
  m4-vocab-p06 merged first), unsigned xcodebuild with derivedDataPath outside the repo.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first if needed. Then in the main checkout: `git merge --no-ff widget-row-actions`; mark
  phase 5 "Completed" in plan.md's phases table and in the phase file; rerun the checks above; `git worktree remove`
  the worktree and `git branch -d widget-row-actions`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m3-widget/plan.md and phase-05 status, your
  report at plans/261124-1415-m3-widget/reports/p05-review.md, and (only if you move logic as above) one new
  OSWidgetKit source file plus its test file.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no install, no group container 22LZWPB3XL.os-widget, no GitHub, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty of your processes at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, merge
commit SHA, status commit SHA, test counts on main after merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
