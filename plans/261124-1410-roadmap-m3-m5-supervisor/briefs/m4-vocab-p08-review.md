# Brief: m4-vocab-p08-review

You are session "m4-vocab-p08-review". Your only job: review branch `vocab-card-pronunciation` (phase 8 of the
vocabulary plan: full `vocab` card and pronunciation in the app) with `/ak-code-review`, fix small findings on the
branch, merge it into main with `--no-ff`, mark phase 8 done in the plan, remove the worktree and branch, and
report. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m4-vocab/plan.md, plans/261124-1415-m4-vocab/phase-08-the-tu-vung-va-phat-am.md, the
  cook report on the branch (plans/261124-1415-m4-vocab/reports/p08-cook.md), docs/architecture.md §3.2 and §6
  "Phát âm", docs/prd.md FR-15 and FR-24..FR-27, apps/macos/OSWidgetKit/Sources/OSWidgetKit/Cards/** (incl.
  CardClick.swift).
- Branch: `vocab-card-pronunciation`, head 54c19ec, worktree
  /Users/onedayin20902/personal/os-widget-wt/vocab-card-pronunciation, based on main 934c66c. main HAS moved since
  (widget row actions merged 5ef2f16 incl. App/Widget and Widget/ files; ingest book 886b34a under crates/cli): merge
  main into the branch before your final checks. Commits: feecb09 VocabContent + ItemContent.vocab (+ the two
  approved out-of-list edits), 6582dee Pronunciation (injected player, 5 s timeout, AVSpeechSynthesizer en-US
  fallback), ce40467 VocabCardView + Variant.vocab + previews, 6518a59 timeout test waits for the result instead of a
  fixed 300 ms sleep, 54c19ec report. Cook reports: swift test 183 (3 runs), cargo 151, unsigned xcodebuild ok.
- Supervisor decisions on cook deviations (2026-11-24 14:5x), all accepted: the two out-of-list edits (one test in
  ModelDecodingTests.swift expects .vocab; CompactCardView `case .vocab: .fallback` in variant(for:) and
  `case .vocab, .unknown:` in detail(for:)) sit in feecb09 because they cannot compile apart; items.json unchanged,
  tests build their own bodies; the lead row wraps to two lines via ViewThatFits for long words; preview checked by
  ImageRenderer (card stays 340 pt).
- Open concern from the cook, decide it by reading: does pressing the pronounce button inside the card also fire the
  card's click handler (CardClick.swift / onCardClick) and mark the card read or open it? If yes, fix it on the
  branch with the smallest change (you may edit Cards/CardClick.swift or VocabCardView.swift for this) and a test if
  the logic is testable; if it cannot be decided by reading, report it and it goes to the acceptance phase.
- Check especially: pronunciation never blocks the main actor; the player and synthesizer are released; audio_url is
  only http(s) (no file: URLs); logs never contain the word or URL; the timeout test is no longer timing-fragile (run
  the suite 3 times); every FR-15 field (word, ipa, pos, definitions, examples, synonyms, antonyms, context) renders
  and missing optional fields leave no empty gaps; no `import WidgetKit` in OSWidgetKit.
- Tests are real: one quick mutation (e.g. skip the speech fallback when audio fails) and confirm a test fails, then
  revert.
- Running in parallel: m3-widget-p05-review (finishing; it already merged 5ef2f16). Nothing else.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Merge main into the branch first. Then in the main checkout: `git merge --no-ff vocab-card-pronunciation`; mark
  phase 8 "Completed" in plan.md's phases table and in the phase file; rerun `cd apps/macos/OSWidgetKit && swift
  test` (≥183), `cargo test --workspace` (≥187) and unsigned xcodebuild with derivedDataPath outside the repo;
  `git worktree remove` the worktree and `git branch -d vocab-card-pronunciation`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m4-vocab/plan.md and phase-08 status, your
  report at plans/261124-1415-m4-vocab/reports/p08-review.md, and Cards/CardClick.swift only for the concern above.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no install, no running the installed app, no group container 22LZWPB3XL.os-widget, no GitHub, no push.
  Network: none needed (tests inject the player).
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No
  plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit paths.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty of your processes at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, the
pronounce-button/card-click answer, mutation result, merge commit SHA, status commit SHA, test counts on main after
merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
