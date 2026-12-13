# Brief: m5-p01-cook

You are session "m5-p01-cook". Your only job: implement phase 1 of the finishing plan (the app reports server errors and
a wrong token) with `/ak-cook`, on its own branch and worktree. You do NOT merge. A review session will review and merge
your branch. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-01-bao-loi-server-va-token.md (your spec),
  phase-07-circuit-breaker-va-gioi-han-tan-suat.md (comes after you on the same SyncEngine.swift: keep your status
  logic separate so phase 7 can add the breaker without rewriting it), and the files the phase lists.
- State: main at 069fd95. cargo 197, swift 194 pass. The installed app is not to be touched; the real-app check is in
  phase 6.
- Operator decision D43 (2026-11-27 22:19, verbatim): "A. Chúng ta chúng ta cũng phải support circuit breaker vaf rate
  limit khi server looix". Your part is "A": online and server errors for ≥ 2 minutes → warning icon in the menu bar and
  a menu line with the last successful sync time; 401/403 → "Token sai" at once with a button that opens Settings;
  offline → "Ngoại tuyến"; no popup for these. The circuit breaker and rate limit are phase 7, not yours.
- Running in parallel: m5-p03-cook (crates/cli, live vocab data) and m5-p04-cook (scripts/usage-report.sh). Disjoint
  files.

Work
1. Branch `sync-status-reporting`, worktree under /Users/onedayin20902/personal/os-widget-wt/.
2. The phase steps: SyncStatus with a pure `next(...)`, SyncEngine publishes it and logs `sync.status` on change,
   network state from SystemTriggers through SyncWiring, app icon, menu line, list banner, Settings button.
3. The tests the phase lists, each failing before the change where the API allows it.
4. Out of scope: circuit breaker, rate limit, other phases, the installed app.

Checks
- `cargo test --workspace` 197; `cd apps/macos/OSWidgetKit && swift test` ≥ 194 plus your new tests.
- In apps/macos: `xcodegen generate` and a compile-only build with `CODE_SIGNING_ALLOWED=NO`. Stop build processes.
- A flaky test: rerun it alone and report it; do not edit it to pass.

Rules
- Write scope: the files listed in the phase, plus plans/261127-2230-m5-hoan-thien/reports/p01-cook.md. Do not touch
  crates/, supabase/, scripts/, docs/, other apps/ files, the installed app, live data.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. Leave the worktree and branch for review.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 20 lines): branch and head SHA, worktree, what changed, tests
before/after, build check, deviations, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
