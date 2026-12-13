# Brief: whats-up-redesign-p06-cook

You are session "whats-up-redesign-p06-cook". Your only job: implement phase 6 (detail window) of the What's up redesign plan with /ak-cook on your own branch and worktree. You do NOT merge to main. The supervisor is session "whats-up-redesign-supervisor". A later session, "whats-up-redesign-p06-review", will review your branch and merge it.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md (Decisions and Validation Log are the operator's and binding) and phase-06-detail-window.md (untracked in the main checkout; read it there, not in your worktree). Read the phase 5 review report plans/261130-1152-whats-up-redesign/reports/review-261130-expanded-item-list.md. Design source of truth: plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html (detail window section; copy values).
- State: main is at e4112c7. Merged: rebrand, theme (Palette, AuroraBackground, PeekShape, ThemeClock in AppEnvironment injected with `.environment(env.themeClock)`), Peek menu bar icon, popup, Aurora widgets, and the expanded list: `ItemDetailContent` (OSWidgetKit/Cards) renders full content per kind; `ItemListView` takes `openDetail: (String) -> Void`; `MenuBarController.openDetail(_:)` (around line 141) currently only logs; ⤢, double-click and "Xem tiếp trong cửa sổ lớn" call it and already mark read in the list. `cd apps/macos/OSWidgetKit && swift test` passes 327 tests in 28 suites.
- Operator read rule (binding): showing an item in the window marks it read. `ItemStore.markRead` does not skip items already read, so check `store.item(id:)?.isRead == false` before calling it (as the list does), including when the user moves with previous/next or the arrow keys.
- The user's /Applications/OSWidget.app is running with the same bundle id: do not launch a second copy or install over it. Render views offscreen to PNG with a throwaway harness outside the repo (not committed) to check layout. On-screen checks move to the final MacBook pass.
- Running in parallel: whats-up-redesign-p08-cook (widget deep links) on its own branch: OSWidgetKit/Widget/DeepLink.swift and its test, apps/macos/project.yml, App/AppDelegate.swift, Widget/ItemsWidgetView.swift, ItemRow.swift, VocabWidgetView.swift. Do not touch those files. Merge order: as they finish; whoever merges second resolves any conflict.

Your files: App/Detail/DetailWindowController.swift (new), App/Detail/DetailWindowView.swift (new), App/MenuBar/MenuBarController.swift (own the controller, fill in `openDetail`), and if the window's selection logic is pure enough to test (neighbour selection on delete/expiry, previous/next bounds), a small OSWidgetKit type with tests under OSWidgetKit/Sources/OSWidgetKit/Detail/ and Tests/OSWidgetKitTests/.

Work
1. Create your own branch and worktree from main e4112c7 (descriptive name with no IDs, e.g. feat/detail-window; worktree outside the main checkout, e.g. ../os-widget-detail-window).
2. Implement phase 6 steps 1–6 exactly as the phase file says: one reusable titled resizable window "What's up", ~900 × 620 pt, frame autosaved; opening closes the popover and activates the app; NavigationSplitView with visible items (unread bold) and the detail pane using ItemDetailContent with larger type and the Aurora band, plus the list's footer actions; toolbar previous/next, ↑/↓, Esc closes; neighbour selected when the shown item is deleted or expires; empty state when none remain; palette and appearance via ThemeClock.
3. Put the neighbour-selection and previous/next logic in a pure, tested type if practical; write those tests first.
4. Out of scope: deep links, widgets, docs.

Checks
- `cd apps/macos/OSWidgetKit && swift test` (count ≥ 327 + your new tests, all pass).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates -derivedDataPath <scratch dir> build` succeeds from your worktree (app and widget).
- `git log --format=%B main..HEAD` and your new files contain no plan, phase or decision IDs.
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: your branch and worktree, limited to "Your files" plus your report. Do not touch main, docs/**, other phase files, /Applications/OSWidget.app, the Worker, supabase/, crates/, or p08's files.
- Conventional commits ending with: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` (use your own model's name). No plan, phase, milestone or gate IDs in code, comments, test names, commits or branch names. `git add` explicit paths only.
- No GitHub, no push. Stop every process you start; delete scratch derived data and throwaway harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message. If one was printed anyway, say where and which item (never the value).
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/. Only the supervisor and the operator write there.
- Write your report to plans/261130-1152-whats-up-redesign/reports/cook-261130-detail-window.md in Vietnamese, committed on your branch. Skip the automatic journal.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: branch name, worktree path, head SHA and every commit SHA, files changed, test counts, the xcodebuild result, what the offscreen renders showed, what is left for the final MacBook pass, deviations from the phase file and why, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
