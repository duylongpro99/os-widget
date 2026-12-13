# Brief: whats-up-follow-ups-p04-cook

You are session "whats-up-follow-ups-p04-cook". Your only job: with /ak-cook, implement phase 4 (vocab widget Peek pose) of the What's up follow-ups plan on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-follow-ups-p04-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md (Decisions, file ownership, success criteria) and plans/261201-1100-whats-up-follow-ups/phase-04-vocab-widget-peek-pose.md, then the files the phase names.
- Main is at 1365bec or later (only other phases' merges and reports). `cd apps/macos/OSWidgetKit && swift test` passes 351 tests in 31 suites.
- Phase 3 is merged (e0fdf68): AuroraInk now lives in OSWidgetKit Theme/AuroraInk.swift and ItemsWidgetView.swift changed; branch from current main.
- Running in parallel on other branches: the phase 2 review (Peek geometry files) and the phase 5 cook (popup files). Do not edit PeekShape.swift, PeekGeometry.swift or PeekIconRenderer.swift.
- The installed app in /Applications/OSWidget.app is left alone; checks are tests and offscreen renders.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. fix/vocab-widget-peek-pose; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-vocab-widget-peek-pose).
2. Do the phase's steps in order, test first where the phase says so. Stay inside the files the phase owns.
3. Run the phase's Validation. Write the phase report where the phase says, commit it on your branch.
4. Do not change the phase status in plan.md or the phase file (the review does that).

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch passes (more than 351 when the phase adds tests).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds on the branch; delete the derived data after.
- Commit messages and changed files contain no plan, phase or decision IDs.

Rules
- Write scope: your branch and worktree, only the files the phase owns plus your report; scratch files outside the repo. Do not touch main, other phases' files, the Keychain token, the App Group data, LaunchServices or pluginkit registrations (except removing a duplicate your own temp build registered, as the setup guide says), network settings, the Worker, supabase/, crates/.
- Do not install, quit or relaunch the installed app.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: branch, worktree, head SHA and every commit SHA, what changed per file, the test and its fail-before/pass-after result, the phase's validation results (with measurements), test count, xcodebuild result, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
