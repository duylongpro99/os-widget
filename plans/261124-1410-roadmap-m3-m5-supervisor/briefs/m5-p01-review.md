# Brief: m5-p01-review

You are session "m5-p01-review". Your only job: review branch `sync-status-reporting` (phase 1 of the finishing plan:
the app reports server errors and a refused token) with `/ak-code-review`, fix small findings on the branch, mark phase
1 done and merge it into main. The supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-01-bao-loi-server-va-token.md,
  phase-07-circuit-breaker-va-gioi-han-tan-suat.md (builds on this code next), and on the branch (head c28e6cf, worktree
  /Users/onedayin20902/personal/os-widget-wt/sync-status-reporting) the cook report
  plans/261127-2230-m5-hoan-thien/reports/p01-cook.md and the diff against main.
- State: main at 069fd95 (cargo 197, swift 194). The supervisor reran swift test in the worktree: 205 passed.
- Operator decision D43 (2026-11-27 22:19, verbatim): "A. Chúng ta chúng ta cũng phải support circuit breaker vaf rate
  limit khi server looix". Phase 1 covers "A": online with server errors for ≥ 2 minutes → warning icon and a menu line
  with the last successful sync time; 401/403 → "Token sai" at once with a button to Settings; offline → "Ngoại tuyến";
  no popup. Circuit breaker and rate limit are phase 7, not this review.
- Supervisor decisions on the cook's deviations:
  1. Triggers.swift edited: accepted (it is the only home of NWPathMonitor). Check the change does not alter the
     existing triggers' behavior and that the path monitor is not started twice.
  2. next() takes and returns SyncStatus.Tracking: accepted if it stays pure and phase 7 can set the server state
     without editing next(); say so in the review report.
  3. The old not_configured test now also waits for the sync.status line: accepted.
  4. SettingsWindow.swift untouched: accepted if the "Mở Cài đặt…" button opens the existing Settings window.
- Check by reading (no live run, no install): the status stream has no retain cycle and ends with the engine; UI
  updates on the main actor; a 401/403 shows "Token sai" at once and a later success clears it; going offline never
  shows the server warning; an error that started before going offline does not count the offline time.
- Running in parallel: m5-p03-review (crates/cli, merging to main) and m5-p04-cook (scripts/, idle). Disjoint files.
  If main moved when you merge, merge again on the new main.

Work
1. Review the diff against the phase requirements, D43 "A", and the checks above. Run a quick mutation (for example the
   120 s threshold to 0, or drop the 401/403 branch) and show at least one new test fails.
2. Fix small findings on the branch, each its own commit with a test where testable.
3. Mark phase 1 Completed in the phase file and in plan.md (status column), as phase 2 was marked. Write
   plans/261127-2230-m5-hoan-thien/reports/p01-review.md. Commit on the branch.
4. On main: `git merge --no-ff sync-status-reporting`, run `cargo test --workspace && (cd apps/macos/OSWidgetKit &&
   swift test)`, a compile-only app build (`xcodegen generate`, `xcodebuild … CODE_SIGNING_ALLOWED=NO`), then remove
   the worktree and delete the branch. Stop build processes.
5. Out of scope: other phases, the installed app, live calls, docs/, crates/, scripts/.

Checks
- After the merge: cargo ≥ 197 (≥ 206 if phase 3 merged first), swift ≥ 205. Build succeeded. No process left running.
- No plan, phase, milestone or decision IDs in code, comments, test names or commit messages.

Rules
- Write scope: the branch's files (the ten files on the branch, plan.md and the phase file status, your review report),
  then the merge commit on main.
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
