# Brief: m4-vocab-p09-review

You are session "m4-vocab-p09-review". Your only job: review branch `vocab-widget-compact` (phase 9 of the
vocabulary plan: compact `vocab` layout in the widget) with `/ak-code-review`, fix small findings on the
branch, merge it into main with `--no-ff`, mark phase 9 done in the plan, remove the worktree and branch, and
report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, plans/261124-1415-m4-vocab/phase-09-bo-cuc-rut-gon-widget.md, the
  cook report on the branch (plans/261124-1415-m4-vocab/reports/p09-cook.md), plans/261124-1415-m3-widget/plan.md
  ("Phối hợp với Giai đoạn 4"), apps/macos/OSWidgetKit/Sources/OSWidgetKit/Cards/Compact/**, Widget/WidgetSize.swift.
- Branch: `vocab-widget-compact`, head 97ec05f, worktree
  /Users/onedayin20902/personal/os-widget-wt/vocab-widget-compact, based on main 641deb2. Commits: b7567e0
  CompactVocabView + Variant.vocab + vocab branch in CompactCardView + 4 tests + previews; 97ec05f report. Cook
  reports: swift test 188, cargo 187, unsigned xcodebuild ok.
- Supervisor decisions on cook deviations (2026-11-24 15:1x), accepted: CompactCardPreviews.swift edited (same
  folder) for previews; large lead row stays 4 lines, so the book context shows only when the item lacks an example
  or synonyms — WidgetSize (shared with the widget plan) is NOT changed now; the full card in popup/list shows the
  context. Vocab bodies missing word/ipa/pos/definition already decode to .unknown and use the fallback.
- An M3 acceptance run is in progress on the installed app (built before this branch). Do NOT install, run or
  reload the installed app; only unit tests and an unsigned build.
- Check especially: layout(for:lines:) never exceeds the line count WidgetSize gives for each row kind and size
  (normal 1, medium lead 2, large lead 4), with long words/ipa truncating instead of wrapping out of the row; no
  pronounce control in the widget; `CompactCardView.variant(for:)` and `detail(for:)` stay exhaustive with no
  default; dark/light readable (dimmed read rows still legible); no `import WidgetKit` in OSWidgetKit.
- Tests are real: one quick mutation (e.g. let layout exceed the line budget) and confirm a test fails, then
  revert.
- Running in parallel: m3-widget-p06-run (installed app, scripts/acceptance-widget.sh, branch widget-acceptance) and
  m4-vocab-p02-cook (supabase/, branch vocab-schema). Disjoint files.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first. Then in the main checkout: `git merge --no-ff vocab-widget-compact`; mark
  phase 9 "Completed" in plan.md's phases table and in the phase file; rerun `cd apps/macos/OSWidgetKit && swift
  test` (≥188), `cargo test --workspace` (≥187) and unsigned xcodebuild with derivedDataPath outside the repo;
  `git worktree remove` the worktree and `git branch -d vocab-widget-compact`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-09 status, your
  report at plans/261124-1415-m4-vocab/reports/p09-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no install, no running the installed app, no group container 22LZWPB3XL.os-widget, no GitHub, no push.
  Network: none needed.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty of your processes at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, mutation result, merge commit SHA, status commit SHA, test counts on main after
merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
