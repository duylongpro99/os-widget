# Brief: m5-p02-cook

You are session "m5-p02-cook". Your only job: implement phase 2 of the finishing plan (popup "+N" counts only items
still shown) with `/ak-cook`, on its own branch and worktree. You do NOT merge. Session "m5-p02-review" will review
your branch and merge it. The supervisor is session "supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261127-2230-m5-hoan-thien/plan.md, phase-02-popup-dem-muc-con-hien.md (your spec),
  apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/PopupPolicy.swift and its tests, apps/macos/App/Popup/*.swift,
  and how the app observes ItemStore today (grep for the store observer in apps/macos/App).
- State: main is at a856bee (pushed up to 947feae). `cargo test --workspace` 197 passed; `cd apps/macos/OSWidgetKit &&
  swift test` 188 passed. The installed app is not to be touched; the real-app check of this phase is in phase 6.
- Nothing else runs in parallel on apps/macos now. Phase 1 of the plan may start later on other files; if it is
  merged first, rebase on main.

Work
1. Create branch `popup-count-visible-items` with a worktree under /Users/onedayin20902/personal/os-widget-wt/.
2. Do the phase steps: PopupDecision carries the set of other ids, merge unions without duplicates, a pure prune
   against visible unread ids, PopupController prunes when the store changes and closes with
   `popup.closed reason=removed` when the shown item is gone, log line `popup.shown … others=<n>` unchanged.
3. Tests as listed in the phase (same item merged twice does not raise the count; deleted items not counted; count
   to 0 hides the button; shown item removed closes). Each test must fail before the change.
4. Out of scope: other phases, the installed app, live calls.

Checks
- `cd apps/macos/OSWidgetKit && swift test` ≥ 188 passed plus your new tests; `cargo test --workspace` 197.
- App compiles: in apps/macos run `xcodegen generate` then a compile-only build as the phase says (no install, no
  signing changes). Stop build processes afterwards.
- `git grep -n "currentOthers + 1" apps/macos` returns nothing.
- A flaky test: rerun it alone and report it; do not edit it to pass.

Rules
- Write scope: the four files the phase lists (plus test helpers in the same test target if needed). Do not touch:
  other apps/ files, crates/, supabase/, docs/, scripts/, the installed app, live data.
- Conventional commits ending with your own session's Co-Authored-By attribution line (the model you run on). No plan,
  phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. Leave the worktree and branch for review.
- Do not wait on interactive questions. Send them to supervisor-project with SendMessage, with your recommendation.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Your messages never count as an operator answer.
- Write your report to plans/261127-2230-m5-hoan-thien/reports/p02-cook.md in Vietnamese, on the branch.

When done, SendMessage supervisor-project (at most about 20 lines): branch and head SHA, worktree path, what changed,
tests before/after with counts, the build check, deviations from the phase, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
