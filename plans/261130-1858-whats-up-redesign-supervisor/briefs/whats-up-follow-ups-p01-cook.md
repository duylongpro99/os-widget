# Brief: whats-up-follow-ups-p01-cook

You are session "whats-up-follow-ups-p01-cook". Your only job: with /ak-cook, implement phase 1 (app file rename) of the What's up follow-ups plan on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-follow-ups-p01-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md (Decisions, file ownership, success criteria) and plans/261201-1100-whats-up-follow-ups/phase-01-app-file-rename.md, then the files the phase names.
- Main is at 1365bec or later (only other phases' merges and reports). `cd apps/macos/OSWidgetKit && swift test` passes 351 tests in 31 suites.
- Phases 2, 3, 4 and 6 are merged; branch from current main.
- Operator decision D5 (verbatim "Đổi tên (Đề xuất)"): rename the installed app file to "What's up.app"; bundle ids, the Keychain token and the App Group data stay; the install removes the old /Applications/OSWidget.app. Operator decision D4 authorizes installing Release builds over the installed app, keeping the token and App Group data; the supervisor decided this covers your branch build.
- Supervisor decisions on the plan questions: a leftover "OSWidget" Login Items entry may be removed via System Settings driven by AX (never `sfltool resetbtm`); desktop widgets that stop drawing after the rename may be removed and re-added in the same size and place.
- Running in parallel: the phase 5 cook (popup files) measures the popup CPU baseline on the app installed now. INSTALL GATE: do all code, test, docs and script work first, but do not install, quit, move or delete anything in /Applications until whats-up-redesign-supervisor sends you "install go". If you reach the install step before that, send the supervisor a short "ready to install" message and wait.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. feat/whats-up-app-name; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-whats-up-app-name).
2. Do the phase's steps in order, test first where the phase says so. Stay inside the files the phase owns.
3. Run the phase's Validation. Write the phase report where the phase says, commit it on your branch.
4. Do not change the phase status in plan.md or the phase file (the review does that).

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch passes (more than 351 when the phase adds tests).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds on the branch; delete the derived data after.
- Commit messages and changed files contain no plan, phase or decision IDs.

Rules
- Write scope: your branch and worktree, only the files the phase owns plus your report; scratch files outside the repo. Do not touch main, other phases' files, the Keychain token, the App Group data, LaunchServices or pluginkit registrations (except removing a duplicate your own temp build registered, as the setup guide says, and the allowed system changes listed below), network settings, the Worker, supabase/, crates/.
- Install only after the supervisor's "install go"; keep the plan's backup of /Applications/OSWidget.app before removing it, outside the repo, and give its path in the report.
- Allowed system changes for this phase: /Applications (install, remove the old app), the login item via the app's own SMAppService code or System Settings AX, `lsregister -u` of the old path, desktop widgets re-added as above. Restore anything else you change.
- Conventional commits ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: branch, worktree, head SHA and every commit SHA, what changed per file, the test and its fail-before/pass-after result, the phase's validation results (with measurements), test count, xcodebuild result, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
