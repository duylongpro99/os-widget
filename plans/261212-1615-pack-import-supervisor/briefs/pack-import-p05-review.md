# Brief: pack-import-p05-review

You are session "pack-import-p05-review". Your only job: review branch `app-vocab-item-kinds` (phase 5, app rendering of item kinds) with /ak-code-review, fix small findings on the branch, merge it into main with `--no-ff`, mark phase 5 done, remove the worktree and branch, and write a report.
The supervisor is session "Enrichment pipeline roadmap supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget (main checkout, on branch main). Branch worktree: /Users/onedayin20902/personal/os-widget-worktrees/app-vocab-item-kinds. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261202-1505-enrichment-pipeline/plan.md and phase-05-app-item-kinds.md; crates/envelope/src/vocab.rs (the rule the app mirrors); the cook's report on the branch, plans/reports/cook-261212-app-vocab-item-kinds.md, and its renders folder plans/reports/cook-app-vocab-item-kinds-renders/ (2.2 MB of PNGs; look at the idiom and long-title ones).
- State: main is at b0d1ee5 or later (another session may merge nothing before you; phase 2 is still in its cook). Branch: b837f51, 1fd34ea, 28f304e from b0d1ee5; merges cleanly (merge-tree). Cook reported swift 519 tests in 46 suites (main 502/45), Debug build succeeded, no app launched.
- Supervisor decisions given to the cook (still binding): kind labels in the app's per-language label set (VocabLanguage.swift); no launch of any build of the app or widget from a worktree (shared App Group store, Login Items); on-device screenshots belong to the live acceptance phase. The server summary for a non-word will read `(idiom) …`; the app must not rely on the summary for the label.
- Cook deviations to judge: widget renders came from a temporary SwiftPM package outside the repo (widget views live in the extension target), so the widget sizes have no committed render test; one `swift build --build-tests` ran outside heavy-run; the first commit's render test only compiles together with the second commit.
- Running in parallel: "pack-import-p02-cook" on supabase/** and possibly crates/envelope/tests/pgtap_fixtures.rs. No shared files. If main moved when you merge, merge anyway (no overlap) and run the suite on the result.
- Other sessions share this machine. Heavy commands take turns: see Checks.

Work
1. Review the diff for correctness against the envelope rule (kind default word, unknown kind → word, ipa/pos required non-blank only for word; blank kind?), view behaviour (IPA row hidden when nil, label = pos else kind label, detail line "(label) gloss"), the 200-character title in popup, compact sizes, widget sizes and detail, accessibility labels if the views have them, and test quality. Run one deliberate mutation (e.g. make the decoder accept a word without ipa) and confirm a test fails; revert it.
2. Decide whether the widget sizes need a committed test (a snapshot or a layout test reachable from the test target). If it can be done in reasonable effort, add it; otherwise record it in the report as a gap for the live acceptance phase.
3. The renders folder: keep at most the PNGs the report references and that show the idiom and long-title cases; if the folder is over 1 MB after that, keep only the most useful ones and say which you removed.
4. Fix small findings on the branch, each its own commit with a test when behaviour changes. A finding that needs an operator decision: report it with your recommendation and do not merge.
5. Merge: in the main checkout, `git merge --no-ff app-vocab-item-kinds` with a conventional merge message. Do not stage or commit any other file of the main checkout: it holds the operator's uncommitted files.
6. Mark phase 5 done: Status `Completed` in the plan.md Phases table and `status: completed` in phase-05's front matter with its checkboxes ticked (step 5 "build and run; screenshot" ticked with a note that the on-device screenshot moved to the live acceptance phase); commit those two files to main.
7. Remove the worktree and delete the branch.

Checks
- Full suite on the merged main: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cargo test --workspace -j 2 -- --test-threads=2 && cd apps/macos/OSWidgetKit && swift test'`, started with `run_in_background`.
- Build on the merged main: `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates build'`, with `run_in_background`. Do not launch the built app. If codesign shows a keychain password dialog, do not answer it; tell the supervisor.
- Every heavy command only this way; a single `swift test --filter <Suite>` may run without the lock. Every cargo call carries `-j 2` and `-- --test-threads=2`.
- Exit 126, 75 or 73, or "operation not permitted": report to the supervisor and stop. Exit 124 or a hung run: check `memory_pressure`, `sysctl vm.swapusage` and `heavy-run.sh --holder`, report, do not rerun.
- After a restart or a `continue`, do not re-run a heavy command until the supervisor confirms it is safe.
- No plan, phase or decision IDs in code, comments, test names, commit messages.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: the branch (apps/macos/**, plans/reports/cook-261212-app-vocab-item-kinds.md and its renders folder), the merge into main, plans/261202-1505-enrichment-pipeline/plan.md and phase-05-app-item-kinds.md (done marks only), your report. Do not touch supabase/**, crates/**, docs/**, other plan files, /Applications, the installed app, its App Group container, Login Items.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  `git add` explicit paths only.
- No GitHub, no push. Stop every process you start (`pgrep -fl OSWidget` shows only the installed app from /Applications).
- Secrets: none. Never open a `.env*` file; never print a credential.
- Do not wait on interactive questions. Send them to the supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261212-1615-pack-import-supervisor/ or under ~/supervisor/.
- Write your report to plans/reports/code-review-261212-app-vocab-item-kinds.md in Vietnamese and commit it to main.

When done, send "Enrichment pipeline roadmap supervisor" (SendMessage) a report of at most about 25 lines: the merge SHA, the done-mark and report commit SHAs; findings and fix commits (SHA each); the mutation and its result; the widget-test decision; renders kept/removed; test counts from the heavy-run output (cargo against 237, swift against 519) and the build result; worktree and branch removed; anything that needs the operator. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
