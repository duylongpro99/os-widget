# Brief: m3-widget-p01-review

You are session "m3-widget-p01-review". Your only job: review branch `widget-extension-target` (phase 1 of the
widget plan) with `/ak-code-review`, fix small findings on the branch, merge it into main with `--no-ff`, mark
phase 1 done in the plan, remove the worktree and branch, and report. The supervisor is session
"supervisor-project".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261124-1415-m3-widget/plan.md (constraints, file-ownership table),
  plans/261124-1415-m3-widget/phase-01-widget-target-va-diem-noi.md, the cook report on the branch
  (plans/261124-1415-m3-widget/reports/p01-cook.md), docs/architecture.md §6, and spikes/widget-probe/ (read only)
  for how the probe's extension was configured.
- Branch: `widget-extension-target`, head c2200bd, worktree /Users/onedayin20902/personal/os-widget-wt/widget-extension-target,
  based on main 2901e8b. main is now at e93a2d5 (plan docs only since then).
- Supervisor checks already done: 5 commits; every changed file is in phase 1's ownership; AppDelegate has exactly
  one added line; `import WidgetKit` absent from OSWidgetKit.
- Supervisor decisions on cook deviations: (1) placeholder types PlaceholderWidget/Provider/Entry accepted, phase 4
  removes them; (2) version keys in the extension Info.plist accepted; (3) the stale "three parts" comment at the top
  of AppDelegate: fix it on the branch (a comment-only edit is allowed even though phase 1 owns only one line);
  (4) cook did not touch plan status: you mark phase 1 done.
- Operator decisions (2026-11-24 14:24): reinstall allowed before 2026-11-30 (D10) — but not in this session;
  signing and install belong to phase 6.
- Running in parallel: m3-widget-p02-cook (branch widget-snapshot-inbox, OSWidgetKit Store/ and Widget/ files of
  phase 2) and m4-vocab-p03-cook (crates/envelope). If main gained the phase-2 merge before yours, rebase or merge
  main and resolve; you are responsible for any conflict on your side.

What to check
- project.yml: extension target type, bundle id local.oswidget.app.widget, embed into app, App Group derived from
  DEVELOPMENT_TEAM like the app, sandbox on, no network.client entitlement for the extension, Team ID set only once.
- Info.plist/entitlements correct for a WidgetKit extension on macOS 26; compare with spikes/widget-probe.
- WidgetWiring/WidgetReloader/InboxWatcher signatures exactly as the plan fixes them (`init(env:)`, `start()`), so
  phases 3 and 5 do not need to touch WidgetWiring or AppDelegate.
- Rebuild yourself: `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget
  -configuration Debug -derivedDataPath <scratch dir outside the repo> CODE_SIGNING_ALLOWED=NO build`, and check the
  .appex is embedded. `swift test` (≥127) and `cargo test --workspace` (92) pass.

Merge
- Fix small findings yourself on the branch, one commit each. A finding that needs an operator decision: report it
  with your recommendation and do not merge.
- Then in the main checkout: `git merge --no-ff widget-extension-target`; mark phase 1 "Completed" in plan.md's
  phases table and in the phase file (a separate commit on main is fine); rerun both test commands on main;
  `git worktree remove` the worktree and `git branch -d widget-extension-target`. Do not push.

Rules
- Write scope: the branch/worktree, the merge on main, plans/261124-1415-m3-widget/plan.md and phase-01 status,
  your report at plans/261124-1415-m3-widget/reports/p01-review.md.
- Do not write, create or delete anything under plans/261124-1410-roadmap-m3-m5-supervisor/ (or any
  plans/*-supervisor/) or ~/supervisor/. Do not touch other branches or worktrees.
- No signing, no -allowProvisioningUpdates, no install, no GitHub, no push, no Supabase/Cloudflare.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or decision IDs in code, comments, test names or commit messages. `git add` explicit
  paths only.
- Stop every process you start (`pgrep -fl "xcodebuild|swift-build"` empty at the end).
- Do not wait on interactive questions. SendMessage supervisor-project with your recommendation.

When done, SendMessage supervisor-project (at most about 25 lines): findings and the fix commit for each, merge
commit SHA, status commit SHA, test counts on main after merge, worktree/branch removed, report path. End with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
