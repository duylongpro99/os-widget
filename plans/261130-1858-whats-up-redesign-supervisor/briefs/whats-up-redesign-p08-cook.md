# Brief: whats-up-redesign-p08-cook

You are session "whats-up-redesign-p08-cook". Your only job: implement phase 8 (widget deep links) of the What's up redesign plan with /ak-cook on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-redesign-p08-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding) and phase-08-widget-deep-links.md (untracked in the main checkout; read it there, not in your worktree).
- State: main is at e4112c7. Merged: rebrand, theme, Peek icon, popup, Aurora widgets (Widget/ItemsWidgetView.swift, ItemRow.swift, VocabWidgetView.swift; views split into …View/…Content; "Xem chi tiết" is a plain label waiting for your Link), and the expanded list: `MenuBarController.showList(focus id: String?)` (around line 107) expands, scrolls to and flashes the item, and marks a collapsed item read (the newest item stays unread). `cd apps/macos/OSWidgetKit && swift test` passes 327 tests in 28 suites.
- Supervisor decision (2026-11-30): a deep-link tap follows the operator's expand-to-read rule through `showList(focus:)`; do not add another read rule.
- The user's /Applications/OSWidget.app is running with the same bundle id: do not launch a second copy or install over it, and do not run `open "whatsup://..."` (it would reach the installed app, or register your debug build's URL scheme with LaunchServices). The manual taps and `open "whatsup://item/unknown"` move to the final MacBook pass.
- Running in parallel: whats-up-redesign-p06-cook (detail window) on its own branch: App/Detail/*, App/MenuBar/MenuBarController.swift, maybe OSWidgetKit/Detail/*. Do not touch those files; call `showList(focus:)` as it is. Merge order: as they finish; whoever merges second resolves any conflict.

Your files: OSWidgetKit/Sources/OSWidgetKit/Widget/DeepLink.swift (new), OSWidgetKit/Tests/OSWidgetKitTests/DeepLinkTests.swift (new), apps/macos/project.yml (`CFBundleURLTypes` with the scheme `whatsup` for the app target only), the regenerated apps/macos/App/Info.plist, App/AppDelegate.swift (`application(_:open:)`), Widget/ItemsWidgetView.swift, ItemRow.swift, VocabWidgetView.swift.

Work
1. Create your own branch and worktree from main e4112c7 (descriptive name with no IDs, e.g. feat/widget-deep-links; worktree outside the main checkout, e.g. ../os-widget-widget-deep-links).
2. Implement phase 8 steps 1–4 exactly as the phase file says. `DeepLink` builds and parses `whatsup://item/<id>` (percent-encode ids safely; anything else, including other hosts, extra path parts and empty ids, parses to nil); tests first. Widget: wrap the hero and each row in `Link(destination:)`; small and vocab widgets use `widgetURL`; read and delete buttons stay intents and must still work inside a Link (check the button does not trigger the Link). App: `application(_:open:)` parses and calls `showList(focus:)`; an unknown or deleted id opens the list without focus.
3. Run `xcodegen generate` and commit the regenerated plist.
4. Out of scope: detail window, list behaviour, docs.

Checks
- `cd apps/macos/OSWidgetKit && swift test` (count ≥ 327 + your new tests, all pass) and `swift test --filter DeepLinkTests`.
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds from your worktree; the built app's Info.plist lists the `whatsup` scheme (`plutil -p`).
- `git diff main -- apps/macos | grep -E '^[-+].*(PRODUCT_BUNDLE_IDENTIFIER|APP_GROUP|Keychain)'` is empty.
- `git log --format=%B main..HEAD` and your new files contain no plan, phase or decision IDs.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your branch and worktree, limited to "Your files" plus your report. Do not touch main, docs/**, other phase files, /Applications/OSWidget.app, LaunchServices registrations, the Worker, supabase/, crates/, or p06's files.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message. If one was printed anyway, say where and which item (never the value).
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/. Only the supervisor and the operator write there.
- Write your report to plans/261130-1152-whats-up-redesign/reports/cook-261130-widget-deep-links.md in Vietnamese, committed on your branch. Skip the automatic journal.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: branch name, worktree path, head SHA and every commit SHA, files changed, test counts (full suite and filter), the xcodebuild and plist result, what is left for the final MacBook pass, deviations from the phase file and why, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
