# Brief: m3-widget-p04-review

You are session "m3-widget-p04-review". Your only job: review branch `widget-items-ui` (phase 4 of the widget plan:
compact card views, widget sizes, items provider and widget view) with `/ak-code-review`, fix small findings on the
branch, merge it into main with `--no-ff`, mark phase 4 done in the plan, remove the worktree and branch, and report.
The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md (incl. "Phối hợp với Giai đoạn 4" and the ownership table),
  plans/261124-1415-m3-widget/phase-04-giao-dien-widget-va-bo-cuc-rut-gon.md, the cook report on the branch
  (plans/261124-1415-m3-widget/reports/p04-cook.md), docs/prd.md FR-11..FR-13, FR-18..FR-20.
- Branch: `widget-items-ui`, head bd90272, worktree /Users/onedayin20902/personal/os-widget-wt/widget-items-ui,
  based on main 8e229c3. main has moved since (M4 CLI under crates/cli only). Cook reports: swift test 158 (149 + 9),
  cargo 105, unsigned xcodebuild ok, no `import WidgetKit` in OSWidgetKit.
- Supervisor decisions on cook deviations (2026-11-24 15:5x), all accepted: WidgetSize.rowLines = 1 for rows after
  the lead row; CompactCardView.detail(for:) public for tests (notification: first line of text, then summary;
  generic without heading/text: summary); previews use CardPreviewSamples plus one weather sample; screenshots by
  ImageRenderer kept out of the repo; App Group failure logs widget.store_unavailable and still logs
  widget.timeline items=0 top=none; the one-line StoreReader change (missing store logged at notice, not error)
  even though StoreReader belongs to phase 2.
- Supervisor decisions M3 Q2–Q5 (14:3x): medium 3 rows / large 6, lead row taller, unread count on top; read items
  shown dimmed; check (unread only) and trash buttons always shown (phase 5 fills them); tapping the row body does
  nothing.
- Known concern: medium fits exactly 3 rows; a two-line lead detail makes SwiftUI compress. Not a blocker; checked
  on the real desktop in phase 6. Note it in your report if you see a cheap fix.
- Running in parallel: m3-widget-p03-review (branch widget-reload-policy: App/Widget/WidgetReloader.swift,
  OSWidgetKit/Widget/WidgetReloadPolicy.swift, scripts/widget-reload-count.sh) and m4-vocab-p06-cook (crates/cli).
  Both reviews edit plan.md status rows: whoever merges second merges main into its branch first and resolves;
  you own conflicts on your side.

What to check
- `CompactCardView.variant(for:)` is an exhaustive switch with no `default`, so M4 adding `.vocab` fails to compile
  until handled; unknown kinds go to the fallback (title + summary).
- Provider: newest first, inbox overlay applied (pending read/delete hidden or dimmed per plan), timeline policy,
  no item content in logs, log level kept by `log show` for widget.timeline.
- The widget.timeline log line format matches what `scripts/widget-reload-count.sh` on branch widget-reload-policy
  parses (read it with `git show widget-reload-policy:scripts/widget-reload-count.sh`; do not edit that branch).
  A mismatch is a finding: fix it on your branch if the fix is in your files, else report it.
- Tests are real: one quick mutation (e.g. drop the read-item dimming or swap row counts) and confirm a test fails,
  then revert.
- On main after merge: `cd apps/macos/OSWidgetKit && swift test` (≥158; more if p03 merged first), `cargo test
  --workspace` (≥151), unsigned xcodebuild with derivedDataPath outside the repo.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- In the main checkout: `git merge --no-ff widget-items-ui`; mark phase 4 "Completed" in plan.md's phases table and
  in the phase file; rerun the checks above; `git worktree remove` the worktree and `git branch -d widget-items-ui`.
  Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m3-widget/plan.md and phase-04 status, your
  report at plans/261124-1415-m3-widget/reports/p04-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no install, no group container 22LZWPB3XL.os-widget, no GitHub, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, log-format match with the count script, merge commit SHA, status commit SHA, test counts on main after
merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
