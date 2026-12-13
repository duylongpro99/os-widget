# Brief: whats-up-redesign-widget-buttons-debug

You are session "whats-up-redesign-widget-buttons-debug". Your only job: with /ak-debug, prove the root cause of two defects found in the final MacBook pass of the What's up redesign, and propose the minimal fix plus a test (or render check) that fails today. Diagnosis only: write no product code, change no file outside your report. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Main is at 6723826 (or later: only an acceptance report may have been added). The Release build of 6723826 is installed in /Applications/OSWidget.app and running. Session "whats-up-redesign-p09-acceptance" is guiding the operator through the manual checklist right now. Do NOT touch the installed app, the widgets on the desktop, the server, the Keychain or the App Group data; do not launch another copy of the app; do not run the acceptance scripts.
- Read: plans/261130-1152-whats-up-redesign/plan.md, phase-07-aurora-widgets.md and phase-08-widget-deep-links.md (in the main checkout), the reports plans/261130-1152-whats-up-redesign/reports/review-261130-aurora-widgets.md, review-261130-widget-deep-links.md, review-261130-expanded-item-list.md, and scripts/acceptance-widget.sh.
- Defect 1 (operator, looking at the desktop widgets, verbatim): "không có nút đọc nào hết". The acceptance script `acceptance-widget.sh read` asks to tap "the check mark" and then waits for a `widget.intent` log line; it timed out three times ("no widget.intent"). The source is supposed to have a "Đã đọc" pill on the hero (medium/large) and a check circle on rows (large), as `Button(intent:)`. Possible causes to separate with evidence: the buttons are not rendered for the sizes/states on the desktop (e.g. only for unread items, hidden behind contentMarginsDisabled/clipping, covered by a Link or overlay, zero-size, wrong `widgetRenderingMode` branch); the installed widget extension is stale (an older appex registered, duplicate widget kinds after the Aurora change, the desktop still showing an old timeline); the intent runs but no longer logs `widget.intent`; or the script's prompt text is stale. Use read-only evidence: source, `git log -p` of the widget files, offscreen renders of each widget view for the states the operator would see (render the real views in a throwaway harness outside the repo), `pluginkit -mAvvv -p com.apple.widgetkit-extension` (read-only), `log show --last 1h --predicate 'subsystem == "local.oswidget.app"'` filtered to widget lines (read-only), and the built appex in /Applications/OSWidget.app.
- Defect 2 (operator, verbatim from the acceptance session): in the list under the menu bar icon, the newest item card's "Thông báo / đã đọc / mới nhất" chips are not aligned on one line. Find the view (App/MenuBar/ExpandedItemCard.swift or the band in it), render it offscreen in light and dark with a long and a short source name, and show why the chips are misaligned.

Work
1. Defect 1: establish which cause holds, with evidence for and against each candidate. State clearly whether the operator's widgets run the current appex.
2. Defect 2: identify the exact layout cause (file:line).
3. For each defect propose the minimal fix (files, a few lines of intent, not a patch to apply) and a test or render check that fails today and passes after the fix. Also say whether scripts/acceptance-widget.sh needs its prompt text updated for the Aurora buttons.
4. Out of scope: fixing anything, other checklist items.

Rules
- Write scope: only your report plans/261130-1152-whats-up-redesign/reports/debug-261130-widget-buttons-and-chips.md (do not commit it; the fix session will commit it with its fix) and scratch files outside the repo. Do not touch main, product code, docs, the installed app, LaunchServices or pluginkit registrations (read-only queries only), the server, the Worker, supabase/, crates/.
- Stop every process you start; delete scratch derived data and harnesses.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a report or message.
- Do not wait on interactive questions. Send them to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked. Do not ask the operator anything directly; the acceptance session owns the operator's attention.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: the root cause of each defect with file:line and the evidence, whether the installed appex is current, the proposed fix and the failing test or render check for each, the acceptance-script note, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
