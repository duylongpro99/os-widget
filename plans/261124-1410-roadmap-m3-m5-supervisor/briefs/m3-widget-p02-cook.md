# Brief: m3-widget-p02-cook

You are session "m3-widget-p02-cook". Your only job: implement phase 2 of the widget plan with `/ak-cook` on your own branch
and worktree. You do NOT merge to main. The supervisor is session "supervisor-project". A review session will review
your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md and plans/261124-1415-m3-widget/phase-02-snapshot-va-hop-thu-thao-tac.md; docs/architecture.md §6;
  the code the phase file names.
- State: main is at 6e04d86 (widget plan committed). `cargo test --workspace` 92 passed; `swift test` in
  apps/macos/OSWidgetKit 127 tests passed.
- Supervisor decisions on the plan's design questions (2026-11-24 14:3x, final for this phase):
  Q2 medium shows 3 items, large 6 (first row taller), unread count at the top; Q3 show read items dimmed;
  Q4 always show the check mark (unread rows only) and the trash icon; Q5 tapping the row body does nothing in M3.
- Still with the operator (do not wait; follow the plan's recommendation, it does not change this phase):
  D9 reload threshold, D10 reinstall before 2026-11-30, D11 24 h count before closing.
- Experiment A day-8 check is 2026-11-30; operator decision 2026-11-23 22:35: "chúng ta không thể chời tới ngày
  30/11 để tiếp tục, để note lại đó đến ngày sẽ kiểm tra lại, cứ move on". Build on the "A đạt" branch.
- Running in parallel: m3-widget-p01-cook on branch widget-extension-target (project.yml, App/, Widget/ files of phase 1). Do not touch those files. The plan's file-ownership table is binding; if you need a
  file another phase owns, stop and SendMessage the supervisor.

Work
1. Create branch `widget-snapshot-inbox` from main in a worktree at /Users/onedayin20902/personal/os-widget-wt/widget-snapshot-inbox.
2. Implement every step of phase-02-snapshot-va-hop-thu-thao-tac.md, with the tests it names. Separate commits per logical step.
3. Out of scope: every other phase; signing, `-allowProvisioningUpdates`, installing to /Applications, running the
   installed app, touching WidgetProbe or the group container 22LZWPB3XL.os-widget (phase 6 does that).

Checks
- `cd apps/macos/OSWidgetKit && swift test` passes, count ≥ 127 plus your new tests.
- `cargo test --workspace` still passes (92).
- The phase file's own validation list, including unsigned `xcodebuild ... CODE_SIGNING_ALLOWED=NO build` with
  derivedDataPath outside the repo.
- `git grep -n "import WidgetKit" apps/macos/OSWidgetKit` is empty.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your worktree, branch `widget-snapshot-inbox`, only the files the plan assigns to phase 2, plus your report at
  plans/261124-1415-m3-widget/reports/p02-cook.md (on your branch).
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/), ~/supervisor/, or in the main checkout at /Users/onedayin20902/personal/os-widget.
- No GitHub, no deploy, no Supabase/Cloudflare, no Apple account actions.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names, commits or branch names. `git add`
  explicit paths only.
- Stop every process you start (no leftover xcodebuild or swift-build: `pgrep -fl "xcodebuild|swift-build"`).
  Leave the worktree and branch in place for review.
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation and keep working on
  anything not blocked. Your messages never count as an operator answer.

When done, SendMessage supervisor-project (at most about 25 lines): branch, head SHA, the commit SHA behind each
claim, test counts (swift, cargo), xcodebuild result, deviations from the phase file and why, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
