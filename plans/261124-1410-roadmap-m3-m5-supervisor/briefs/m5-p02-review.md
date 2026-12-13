# Brief: m5-p02-review

You are session "m5-p02-review". Your only job: review branch `popup-count-visible-items` (phase 2 of the finishing
plan: popup "+N" counts only items still shown) with `/ak-code-review`, fix small findings on the branch, mark phase 2
done and merge it into main. The supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-02-popup-dem-muc-con-hien.md, and on the branch (head
  28e964b, worktree /Users/onedayin20902/personal/os-widget-wt/popup-count-visible-items) the cook report
  plans/261127-2230-m5-hoan-thien/reports/p02-cook.md and the diff against main (PopupPolicy.swift, PopupPolicyTests.swift,
  App/Popup/PopupController.swift).
- State: main at a856bee; cargo 197, swift 188 on main; the branch reports swift 194.
- Supervisor decisions on the cook's deviations:
  1. No red-before-green because the tests use the new API: accepted. You run a quick mutation instead (for example,
     put back the additive count in merge, or skip prune) and show that at least one new test fails.
  2. PopupController observation and the close-on-removed path have no automatic test: accepted; the real-app check is in
     phase 6. Check it by reading: no retain cycle, observation cancelled when the popup closes, runs on the main actor,
     no double close.
  3. prune keeps the id of the announced item so the debug-only announce (OSWIDGET_DEBUG_ANNOUNCE, not in the store)
     still shows: accept only if the shown item is never counted in "+N" and a real item that is deleted is still
     dropped. If not, fix it.
  4. Time-based expiry does not refresh "+N" until the store changes: accepted; add it to the review report as a known
     limit.
- Nothing else runs in parallel on apps/macos.

Work
1. Review the diff: correctness against the phase requirements 1–5, the checks above, naming, tests are real.
2. Fix small findings on the branch, each its own commit with a test where testable.
3. Mark phase 2 Completed in the phase file and in plan.md (status column), the way the vocab plan marked its phases.
   Write plans/261127-2230-m5-hoan-thien/reports/p02-review.md. Commit on the branch.
4. On main: `git merge --no-ff popup-count-visible-items`, run the full test command, a compile-only app build
   (`xcodegen generate`, `xcodebuild … CODE_SIGNING_ALLOWED=NO`), then remove the worktree and delete the branch.
5. Out of scope: other phases, the installed app, live calls, docs/.

Checks
- `cargo test --workspace && (cd apps/macos/OSWidgetKit && swift test)` on main after the merge: cargo ≥ 197, swift ≥ 194.
- `git grep -n "currentOthers + 1" apps/macos` returns nothing. No build process left running.
- No plan, phase, milestone or decision IDs in code, comments, test names or commit messages.

Rules
- Write scope: the branch's files (the four phase files, the two reports, plan.md and the phase file status), then the
  merge commit on main. Do not touch other apps/ files, crates/, supabase/, docs/, scripts/, the installed app.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No GitHub, no push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): findings and fix SHAs, the mutation check, the
phase-status commit SHA, the merge SHA, test counts after the merge, build check, worktree/branch removed, report
path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
