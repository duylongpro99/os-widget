# Brief: local-reminders-p02-cook

You are session "local-reminders-p02-cook". Your only job: with /ak-cook, implement phase 2 (local reminder items in the store) of the Local reminders plan on your own branch and worktree. You do NOT merge to main. The supervisor is session "local-reminders-supervisor". A later session, "local-reminders-p02-review", will review and merge.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully, from the main checkout by absolute path (the plan folder is untracked, so your worktree will not contain it): /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/plan.md (Decisions, Non-goals, Success Criteria, Validation Log) and /Users/onedayin20902/personal/os-widget/plans/261201-1150-local-reminders/phase-02-local-reminder-items.md, then the files the phase names and docs/architecture.md §3.2 and §4.1.
- Main is at 67f7e31. `cd apps/macos/OSWidgetKit && swift test` passes 377 tests in 36 suites. Line numbers in the phase were checked today: `replaceAll` ItemStore.swift:139, `announce` :149, `enqueue` :225, `PopupPolicy.swift:83`.
- Operator decisions already in the plan: a fired reminder is an `Item` of kind `notification` with id `local-reminder-<uuid>`; reminders get their own popup toggle through `Item.popupKey` ("reminder").
- Running in parallel: "local-reminders-p01-cook" on its own branch adds only new files under `Sources/OSWidgetKit/Reminders/` and `ReminderCoreTests.swift`. Do not create anything there.
- Phase 3 calls `fireReminder(id:title:text:)`, `updateReminderItem(id:title:text:)`, `removeReminderItem(id:)`, `Item.isLocal` and `Item.popupKey`. Keep exactly these names and signatures.

Work
1. Create your own branch and worktree from current main (descriptive branch name with no IDs, e.g. feat/local-reminder-items; worktree outside the main checkout, e.g. /Users/onedayin20902/personal/os-widget-local-reminder-items).
2. Do the phase's steps in order, tests with the code, and write every test the phase lists.
3. Run the phase's Verification. Write your report to plans/reports/cook-261202-local-reminder-items.md on your branch and commit it.
4. Out of scope: phases 1, 3 and 4; `App/` (including `StatusMenu.swift`, which phase 3 changes); the sync engine and the Worker; the phase status in plan.md or the phase file (the review sets it).

Checks
- `cd apps/macos/OSWidgetKit && swift test --filter LocalReminderItemTests` passes, then `swift test` passes with more than 377 tests, in particular `StoreApplyTests`, `QueueTests`, `ActionInboxTests` and the existing `PopupPolicyTests`, none of them edited to pass.
- Show fail-before for the two rules that protect data: with the `replaceAll` change reverted a local row is lost, and with the `enqueue` short-circuit reverted a local id enters `queue`. Restore after.
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds on the branch (the app and widget compile against the changed store); delete the derived data after.
- Commit messages, code comments, test names and the branch name contain no plan, phase or decision IDs.
- A flaky test: rerun it alone and report it; do not edit the test to pass. `VocabTests audioThatDoesNotStartInTimeIsSpoken` is known to fail under heavy machine load.

Rules
- Write scope: your branch and worktree, only `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift`, `Model/Item.swift`, `Popup/PopupPolicy.swift`, `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/LocalReminderItemTests.swift` and your report; scratch files outside the repo. If a compile error forces a one-line change elsewhere, make it and report it. Do not touch main, the plan folder, other phases' files, the Keychain token, the App Group data, LaunchServices or pluginkit registrations (except removing a duplicate your own temp build registered, as docs/setup-guide.md says), the Worker, supabase/, crates/.
- Do not install, quit or relaunch the installed /Applications/What's up.app.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: branch, worktree, head SHA and every commit SHA, what changed per file with file:line for `isLocal`, `popupKey`, `fireReminder`, the `replaceAll` rule and the `enqueue` short-circuit, the tests and the two fail-before results, test count, xcodebuild result, the report path, and any deviation from the phase with its reason. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
