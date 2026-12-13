# Brief: m5-p07-review

You are session "m5-p07-review". Your only job: review branch `sync-circuit-breaker` (phase 7 of the finishing plan:
circuit breaker and request rate limit when the server fails) with `/ak-code-review`, fix small findings on the branch,
mark phase 7 done and merge it into main. The supervisor is session "supervisor-project". You do NOT push.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-07-circuit-breaker-va-gioi-han-tan-suat.md,
  reports/p01-review.md (the two notes this phase had to handle), and on the branch (head 018b13a, worktree
  /Users/onedayin20902/personal/os-widget-wt/sync-circuit-breaker) the cook report
  plans/261127-2230-m5-hoan-thien/reports/p07-cook.md and the diff against main.
- State: main at 79f6eda (cargo 206, swift 206). The supervisor reran swift test in the worktree: 237 passed.
- Operator decisions, verbatim: D43 (2026-11-27 22:19) "A. Chúng ta chúng ta cũng phải support circuit breaker vaf
  rate limit khi server looix"; D45 (2026-11-28) "A" = the plan's numbers: online, 5 failed rounds in a row → stop
  calling the server; pause 30 s doubling, at most 15 min, jitter ±20%; 429/503 Retry-After → pause at least that long
  (at most 15 min); 401/403 stop until config changes, retry every 30 min, "Thử lại ngay" button; 20-request burst then
  1 per 6 s; Realtime reconnect at most 20 per hour. These numbers are fixed.
- Supervisor decisions on the cook's deviations:
  1. SyncWiring.swift and MenuBarController.swift edited for wiring (didWake, settingsChanged, syncSucceeded, "Thử lại
     ngay"): accepted if the edits are wiring only.
  2. The old backoff test only gains networkUp:false with the same sequence; the online sequence is in a new test:
     accepted.
  3. Jitter applied after the 15-minute cap (max 1080 s): accepted, it is the phase formula min(30 s × 2^k, 15 min) ×
     jitter, which D45 "A" chose. Say so in the review report.
  4. Blocked rounds still publish the current status: accepted if no status flicker results (check by reading).
  5. didWake resets the status error streak and the closed-state failure count, an open circuit keeps its pause; 404 and
     decode errors do not count toward the breaker: accepted, both have tests; confirm the tests are real.
- Check by reading (no live run, no install): no timer or task leaks when the engine is released; all UI updates on the
  main actor; a request is never dropped from the queue when the budget is empty, only delayed; Retry-After above 15 min
  is capped; "Thử lại ngay" runs exactly one round even if pressed repeatedly.
- Running in parallel: m5-p08-cook (writes plans/261127-2230-m5-hoan-thien/reports/producer-blog.md and maybe the phase
  8 status in plan.md on main). If plan.md conflicts when you merge, keep both rows' statuses.

Work
1. Review the diff against the phase requirements, D45 and the checks above. Run a quick mutation of your own (for
   example the failure threshold 5 → 4, or the budget refill) and show at least one new test fails.
2. Fix small findings on the branch, each its own commit with a test where testable.
3. Mark phase 7 Completed in the phase file and in plan.md (status column). Write
   plans/261127-2230-m5-hoan-thien/reports/p07-review.md. Commit on the branch.
4. On main: `git merge --no-ff sync-circuit-breaker`, run `cargo test --workspace && (cd apps/macos/OSWidgetKit &&
   swift test)`, a compile-only app build (`xcodegen generate`, `xcodebuild … CODE_SIGNING_ALLOWED=NO`), then remove the
   worktree and delete the branch. Stop build processes.
5. Out of scope: other phases, the installed app, live calls, docs/, crates/, scripts/.

Checks
- After the merge: cargo ≥ 206, swift ≥ 237. Build succeeded. No process left running.
- No plan, phase, milestone or decision IDs in code, comments, test names or commit messages.

Rules
- Write scope: the branch's files, plan.md and the phase file status, your review report; then the merge commit on main.
- No command may print a secret (operator rule D46); you should not need any.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on).
  `git add` explicit paths only. No GitHub, no push.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): findings and fix SHAs, the mutation check, the
phase-status commit SHA, the merge SHA, test counts after the merge, build check, worktree/branch removed, report path.
End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
