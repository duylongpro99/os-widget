# Brief: m3-widget-p02-review

You are session "m3-widget-p02-review". Your only job: review branch `widget-snapshot-inbox` (phase 2 of the widget
plan) with `/ak-code-review`, fix small findings on the branch, merge it into main with `--no-ff`, mark phase 2 done
in the plan, remove the worktree and branch, and report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md (constraints, file ownership, cross-process write design),
  plans/261124-1415-m3-widget/phase-02-snapshot-va-hop-thu-thao-tac.md, the cook report on the branch
  (plans/261124-1415-m3-widget/reports/p02-cook.md), docs/architecture.md §5 (action queue rules) and §6.
- Branch: `widget-snapshot-inbox`, head d47b3be, worktree /Users/onedayin20902/personal/os-widget-wt/widget-snapshot-inbox,
  based on main 2901e8b. main is now at 2bafd4d: phase 1 merged (06eaf26) — project.yml, App/Widget/*, Widget/*,
  OSWidgetKit/Sources/OSWidgetKit/Widget/WidgetKind.swift. Your branch adds other files in that same Widget/ folder
  of the package; merge main into the branch (or merge and resolve on main) and you own any conflict.
- Cook reports: swift test 149 (127 + 22), the three new suites run 5 times without flakes, cargo 92, unsigned
  xcodebuild ok. Model/Item.swift gains only `Log.widget` (allowed by the phase file).
- Supervisor decisions on cook deviations (2026-11-24 15:0x):
  (1) `contents()` and `removeCorrupt(_:)` added to ActionInbox: accepted.
  (2) drain uses the widget's tap time and skips "read" for already-read items: accepted, check that delete still
      wins over read and that a re-drain after a crash leaves the queue unchanged (architecture §5).
  (3) a file whose name differs from the id inside is treated as corrupt and deleted: accepted.
  (4) unreadCount counts all items, so reading an item beyond the visible rows changes the snapshot: accepted —
      the widget header shows the unread count, so that is a real content change and phase 3 reloads on it.
  (5) M2 fixture inline in the test: accepted.
  Leftover `.tmp-` files from a widget killed mid-write: accepted as harmless; note in follow-ups only.
- Running in parallel: m4-vocab-p03-review (crates/envelope, merges into main). Disjoint files.

What to check
- StoreReader never writes or locks store.json and never changes its mtime; ItemStore remains the only writer.
- ActionInbox write is atomic (temp + rename in the same directory); drain is idempotent; concurrency test is real.
- Tests are real: run one quick mutation (e.g. make drain apply an action twice, or skip the rename) and confirm a
  test fails, then revert.
- On main after merge: `cd apps/macos/OSWidgetKit && swift test` (≥149), `cargo test --workspace` (≥92), and the
  unsigned xcodebuild with derivedDataPath outside the repo.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- In the main checkout: `git merge --no-ff widget-snapshot-inbox`; mark phase 2 "Completed" in plan.md's phases
  table and in the phase file; rerun the checks above; `git worktree remove` the worktree and
  `git branch -d widget-snapshot-inbox`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m3-widget/plan.md and phase-02 status, your
  report at plans/261124-1415-m3-widget/reports/p02-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no install, no group container 22LZWPB3XL.os-widget, no GitHub, no push.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit
  paths only.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation
result, merge commit SHA, status commit SHA, test counts on main after merge, worktree/branch removed, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
