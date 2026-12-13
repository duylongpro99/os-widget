# Brief: whats-up-follow-ups-plan

You are session "whats-up-follow-ups-plan". Your only job: with /ak-plan, write an implementation plan for the follow-ups of the finished What's up redesign, committed on main. You write no product code. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Plan language: English (like the redesign plan); report in Vietnamese.
- Main is at 8dbc627 (pushed). `cd apps/macos/OSWidgetKit && swift test` passes 351. The Release build with the large-widget fix is installed in /Applications/OSWidget.app.
- Read fully: plans/261130-1152-whats-up-redesign/plan.md and phase-09-verification-and-docs.md (Outcome, not-verified list), the reports acceptance-261130-self-check.md, review-261201-large-widget-fix.md, review-261130-peek-menu-bar-icon.md or the p03 review report (offline arc), the p04 and p07 review reports (countdown, vocab Peek), docs/setup-guide.md, scripts/acceptance-menu-bar.sh, scripts/acceptance-widget.sh, apps/macos/project.yml, and the code each item touches.
- Operator decisions (verbatim answers):
  - D5 "Đổi tên (Đề xuất)": rename the installed app file to "What's up.app" so Login Items shows "What's up". Bundle ids, the Keychain token and the App Group data stay. The install removes the old /Applications/OSWidget.app. Install steps, scripts and docs follow the new path.
  - D6 "Theo hệ thống": relative times keep following the system locale. No change.
- Supervisor decisions: "previous newest item collapses while the list is open" is accepted behaviour (no change). The offline and attention icon states stay render-verified (turning Wi-Fi off would cut every Claude session on this Mac; the token must not be touched). The backup of the pre-redesign app in /private/tmp needs no action.

Scope (one phase each unless files force grouping; you decide order and grouping from file ownership)
1. App file rename (D5): the product/app bundle name becomes "What's up" (decide with evidence how XcodeGen PRODUCT_NAME, the executable name, the widget extension's host path, SMAppService login item registration, LaunchServices and the App Group behave; keep bundle ids, module and target names). Migration on an installed Mac: the old OSWidget.app is removed, the login item points at the new app, token and widget data survive, no duplicate login item or widget extension. Update docs/setup-guide.md section 1, apps/macos/README.md, the scripts (paths, process names, preflight) and any doc naming the old path.
2. Peek offline state with the unread badge: the badge's clear ring erases the right end of the dashed arc; fix so both read at 18 pt.
3. Widgets in accented/vibrant rendering mode: the "Đã đọc" pill must be distinguishable from "Xem chi tiết", and the ✓ on large rows must be clearly visible.
4. Vocab widget: its Peek pose follows the vocab item, not the unread count of all items.
5. Popup countdown bar: replace the per-frame TimelineView(.animation) with a cheaper schedule that still looks continuous; measure CPU before and after on the installed app.
6. scripts/acceptance-menu-bar.sh criterion 6: update the prompt for the vocab view (word and summary, no title).
7. Final on-device verification (last phase): install, then by a session itself: the small items widget and both vocab widget sizes on the desktop (add them through Edit Widgets, as the large-widget debug session did, and remove what it added), the idle blink seen on the menu bar within 3 minutes, Reduce Motion, the fixed items above, Login Items shows "What's up", `scripts/acceptance-widget.sh large-draw` and preflight PASS. Phase 7 marks the plan done.

Work
1. Each phase file: context, requirements, files it owns, steps, a test or render check that fails today where the item is code, validation, risks, rollback. Keep phases small; disjoint file ownership where possible so the supervisor can run up to 3 in parallel; write a file-ownership table and dependencies in plan.md.
2. Success criteria in plan.md that a machine can check.
3. List any question that only the operator can answer in plan.md under "Unresolved questions", with your recommendation; do not ask the operator yourself.
4. Commit the plan folder plans/261201-1100-whats-up-follow-ups/ on main alone.

Rules
- Write scope: plans/261201-1100-whats-up-follow-ups/ only. Do not touch product code, docs, scripts, other plans, /Applications, the server, the Keychain.
- Conventional commit ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` the plan path only. No GitHub, no push.
- Never print a secret.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 20 lines: the plan path and commit SHA, the phases with their files and dependencies, which can run in parallel, the success criteria, the rename approach in two lines, and any unresolved question with your recommendation. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
