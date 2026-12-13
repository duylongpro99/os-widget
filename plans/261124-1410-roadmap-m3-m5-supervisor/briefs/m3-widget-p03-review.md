# Brief: m3-widget-p03-review

You are session "m3-widget-p03-review". Your only job: review branch `widget-reload-policy` (phase 3 of the widget
plan: reload policy, app reloader, count script) with `/ak-code-review`, fix small findings on the branch, merge it
into main with `--no-ff`, mark phase 3 done in the plan, remove the worktree and branch, and report. The supervisor
is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md, plans/261124-1415-m3-widget/phase-03-chinh-sach-reload-va-dem.md,
  the cook report on the branch (plans/261124-1415-m3-widget/reports/p03-cook.md), docs/prd.md NFR-2,
  plans/261122-0754-m0-kiem-chung-worker-rust/reports/b-results.md.
- Branch: `widget-reload-policy`, head 9c9e2f3, worktree /Users/onedayin20902/personal/os-widget-wt/widget-reload-policy,
  based on main 8e229c3. main has moved since (M4 CLI under crates/cli only). Cook reports: swift test 158, cargo 105,
  unsigned xcodebuild ok, script on the sample prints requests=7 min_gap_ms=5000 within_5s=85.7 timelines=9
  verdict=FAIL (the sample has one deliberate 8 s delay).
- Operator answer D9 (2026-11-24 14:24, "A"): pass = in 24 h at most 40 app reload requests, no two less than 5 s
  apart, at least 95% followed by a timeline within 5 s. Check the script applies exactly this.
- Supervisor decisions on cook deviations (2026-11-24 15:5x), all accepted: Co-Authored-By trailer names the model
  the session actually ran on (Sonnet); WidgetReloader calls StoreLocation.appGroup() itself for the inbox and the
  no_container case; WidgetReloader.init gains three defaulted parameters (policy, clock, reload function) while
  `init(env:)` and `start()` keep their signatures; one extra debug log line on schedule.
- The app target has no test target, so WidgetReloader has no unit test; the policy carries the logic. Check that
  the reloader is a thin shell over the tested policy, and that coalescing (≥5 s, reload only on snapshot change,
  unread-count change counts) holds by reading it.
- Running in parallel: m3-widget-p04-review (merges branch widget-items-ui: Widget/*, Cards/Compact/*,
  WidgetSize.swift; it logs widget.timeline lines your script parses) and m4-vocab-p06-cook (crates/cli). Both
  reviews edit plan.md status rows: whoever merges second merges main into its branch first and resolves; you own
  conflicts on your side.

What to check
- Policy correctness incl. edge cases: first snapshot, identical snapshot, burst of changes, clock going backwards.
- Log lines are at a level `log show` keeps (notice or above for counted events) and contain no item content.
- Script: bash -n, shellcheck, verdict logic vs D9, works on `--input` and on live `log show` arguments (do not run
  it against the live log for 24 h; one `--last 5m` call is fine).
- Tests are real: one quick mutation (e.g. drop the 5 s minimum gap) and confirm a test fails, then revert.
- On main after merge: `cd apps/macos/OSWidgetKit && swift test` (≥158), `cargo test --workspace` (≥151), unsigned
  xcodebuild with derivedDataPath outside the repo.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- In the main checkout: `git merge --no-ff widget-reload-policy`; mark phase 3 "Completed" in plan.md's phases table
  and in the phase file; rerun the checks above; `git worktree remove` the worktree and
  `git branch -d widget-reload-policy`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m3-widget/plan.md and phase-03 status, your
  report at plans/261124-1415-m3-widget/reports/p03-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no install, no group container 22LZWPB3XL.os-widget, no GitHub, no push.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, merge commit SHA, status commit SHA, test counts on main after merge, worktree/branch removed, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
