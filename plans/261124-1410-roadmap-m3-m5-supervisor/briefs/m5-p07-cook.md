# Brief: m5-p07-cook

You are session "m5-p07-cook". Your only job: implement phase 7 of the finishing plan (circuit breaker and request rate
limit when the server fails) with `/ak-cook`, on its own branch and worktree. You do NOT merge. A review session will
review and merge your branch. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-07-circuit-breaker-va-gioi-han-tan-suat.md (your spec),
  phase-01-bao-loi-server-va-token.md and reports/p01-review.md (phase 1 is merged; its SyncStatus.Tracking is where
  you set the server state without editing next()), and the files the phase lists.
- State: main at db1ab1a. cargo 206, swift 206 pass. The installed app is not to be touched; the real-app check is in
  phase 6.
- Operator decisions, verbatim:
  - D43 (2026-11-27 22:19): "A. Chúng ta chúng ta cũng phải support circuit breaker vaf rate limit khi server looix".
  - D45 (2026-11-28, file): "A" — the plan's numbers: online, 5 failed sync rounds in a row → stop calling the server;
    pause 30 s doubling per further failure, at most 15 min, random jitter ±20%; 429/503 with Retry-After → pause at
    least that long (at most 15 min); 401/403 stop until the config changes, retry every 30 min, with a "Thử lại ngay"
    button; at most 20 requests in a burst, then 1 per 6 s (10/min); Realtime reconnects at most 20 times per hour.
    These numbers are fixed; do not change them.
- Notes from the phase 1 review to handle here: the error streak is not reset when the Mac sleeps, so the warning can
  flash right after wake; non-temporary errors (404, decode) also count as "server unreachable". Decide with a test
  whether each belongs in the breaker's failure count (the phase says temporary errors: network, 408, 429, 5xx) and say
  what you chose in the report.
- Nothing else runs on apps/macos now. m5-p04-cook works on scripts/ (disjoint).

Work
1. Branch `sync-circuit-breaker`, worktree under /Users/onedayin20902/personal/os-widget-wt/.
2. The phase steps: pure CircuitBreaker and RequestBudget with injected clock and jitter; SyncEngine asks the breaker
   before a round and the budget before each request; APIError carries retryAfter for 429/503; RealtimeSignal jitter and
   the 20-per-hour cap; menu line "thử lại lúc HH:MM" and "Thử lại ngay".
3. The tests the phase lists (fake clock, fixed jitter), each failing before the change where the API allows it. The
   existing test `retriesBackOffAndResetAfterSuccess` may change only as far as the phase says; explain any change.
4. Out of scope: other phases, the installed app, live calls.

Checks
- `cargo test --workspace` 206; `cd apps/macos/OSWidgetKit && swift test` ≥ 206 plus your new tests.
- In apps/macos: `xcodegen generate` and a compile-only build with `CODE_SIGNING_ALLOWED=NO`. Stop build processes.
- A flaky test: rerun it alone and report it; do not edit it to pass. Timing tests use the fake clock only.

Rules
- Write scope: the files listed in the phase, plus plans/261127-2230-m5-hoan-thien/reports/p07-cook.md. Do not touch
  crates/, supabase/, scripts/, docs/, other apps/ files, the installed app, live data.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. Leave the worktree and branch for review.
- No command may print a secret (operator rule D46): never print Keychain values or tokens; you should not need any.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): branch and head SHA, worktree, what changed, tests
before/after, build check, the choice on the two review notes, deviations, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
