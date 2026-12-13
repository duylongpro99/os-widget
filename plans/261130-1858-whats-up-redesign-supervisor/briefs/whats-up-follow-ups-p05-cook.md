# Brief: whats-up-follow-ups-p05-cook

You are session "whats-up-follow-ups-p05-cook". Your only job: with /ak-cook, implement phase 5 (popup countdown bar) of the What's up follow-ups plan on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-follow-ups-p05-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1100-whats-up-follow-ups/plan.md (Decisions, file ownership, success criteria) and plans/261201-1100-whats-up-follow-ups/phase-05-popup-countdown-bar.md, then the files the phase names.
- Main is at 1365bec or later (only other phases' merges and reports). `cd apps/macos/OSWidgetKit && swift test` passes 351 tests in 31 suites.
- Running in parallel on other branches: the other cook sessions of this wave (p03 widget accented mode, p06 criterion 6 prompt). They do not install the app and do not publish test items, except as noted.
- Step 1 (CPU baseline) runs on the installed app with `scripts/acceptance-menu-bar.sh 1`, which publishes and deletes its own test items; that is allowed. Step 4 may quit the installed app to run a temp Debug build; relaunch /Applications/OSWidget.app afterwards and leave exactly one app process and one widget extension.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. perf/popup-countdown-bar; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-popup-countdown-bar).
2. Do the phase's steps in order, test first where the phase says so. Stay inside the files the phase owns.
3. Run the phase's Validation. Write the phase report where the phase says, commit it on your branch.
4. Do not change the phase status in plan.md or the phase file (the review does that).

Checks
- `cd apps/macos/OSWidgetKit && swift test` on the branch passes (more than 351 when the phase adds tests).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds on the branch; delete the derived data after.
- Commit messages and changed files contain no plan, phase or decision IDs.

Rules
- Write scope: your branch and worktree, only the files the phase owns plus your report; scratch files outside the repo. Do not touch main, other phases' files, the Keychain token, the App Group data, LaunchServices or pluginkit registrations (except removing a duplicate your own temp build registered, as the setup guide says), network settings, the Worker, supabase/, crates/.
- Do not install over /Applications/OSWidget.app.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: branch, worktree, head SHA and every commit SHA, what changed per file, the test and its fail-before/pass-after result, the phase's validation results (with measurements), test count, xcodebuild result, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
