# Brief: whats-up-redesign-large-widget-debug

You are session "whats-up-redesign-large-widget-debug". Your only job: with /ak-debug, prove why the large What's up items widget renders blank on this Mac's desktop, and propose the minimal fix with a check that fails today. Write no product code. The supervisor is session "whats-up-redesign-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Main is at 853336f. The Release build of 040a1ef is installed in /Applications/OSWidget.app and running (one app process, one widget extension). `swift test` passes 351.
- Read fully: plans/261130-1152-whats-up-redesign/reports/acceptance-261130-self-check.md (section "Lỗi widget lớn" and the evidence names; the evidence files are in that session's scratchpad under /private/tmp/claude-501/, find them by name), reports/debug-261130-widget-buttons-and-chips.md (the earlier stale-extension cause), review-261130-aurora-widgets.md, phase-07-aurora-widgets.md, and the widget source under apps/macos (items widget, its large view, timeline provider, Info.plist/kind ids).
- Symptom: the `systemLarge` OSWidgetItems widget (344x344) shows only its background, white in light and black in dark. The medium items widget next to it draws correctly. `widget.timeline family=large` is still logged, and an offscreen render of the same view at 344x344 draws fully. It stayed blank after `pkill -x OSWidgetWidget`. Its AX tree has the elements ("What's up", "20 mới", 15 buttons), but every element has width 0, and the "mới" count is older than the real one. NotificationCenter logs "Tapped widget was not flagged as visible" when it is tapped. The widget's AX window still carries the old name "OS Widget", so it was probably added from a pre-redesign build.

Work
1. Separate the candidate causes with evidence for and against each: a stale widget instance or configuration from the old build (old kind, intent or configuration that the new extension does not match); the large view exceeding WidgetKit limits on the real desktop (view size or archive budget, too many views or images, a GeometryReader or frame giving zero width, `containerBackground` or `contentMarginsDisabled` behaviour); the large timeline entry failing to encode or render only in the system renderer (look in `log show` for chronod, WidgetKit, NotificationCenter and the extension around a reload, for example `WidgetCenter` reload via the app or `pkill`); a difference between the offscreen render and the system (rendering mode, locale, dynamic type).
2. You may remove the large items widget from the desktop and add it again in the same size and place (through the desktop's Edit Widgets UI driven by System Events or real clicks), as evidence for or against the stale-instance cause. If you cannot automate it, do not ask the operator yourself: say so in the report as the one step the operator must do, with exact clicks. Leave every other widget and window as you found it.
3. Identify the cause (file:line when it is in code) and propose the minimal fix plus a test or render check that fails today and passes after the fix. If the cause is the stale instance only (re-added widget draws correctly), say whether the install steps in docs/setup-guide.md need one more sentence, and how the operator's remaining large-widget checks (tap a row, tap the ✓, the large part of `scripts/acceptance-widget.sh 2`, `read` and `checklist`) can be finished: run the ones you can with real clicks, as the self-check session did on the medium widget, and record the results.
4. Out of scope: fixing code, docs or scripts; other checklist items.

Rules
- Write scope: your report plans/261130-1152-whats-up-redesign/reports/debug-261201-large-widget-blank.md, committed on main alone; scratch files outside the repo; removing and re-adding the large items widget on the desktop; test items on the server that you delete at the end (only through the acceptance scripts' own publish and cleanup). Do not touch product code, docs, scripts, plan or phase files, the installed app bundle, LaunchServices or pluginkit registrations (read-only queries only), the Keychain, the App Group data, network settings, the Worker, supabase/, crates/.
- Conventional commit ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` the report path only. No GitHub, no push.
- Stop every process you start; leave exactly one app process. Restore any setting you change.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`.
- Do not ask the operator anything. Send questions to whats-up-redesign-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261130-1858-whats-up-redesign-supervisor/ or under ~/supervisor/.

When done, send whats-up-redesign-supervisor (SendMessage) a report of at most about 25 lines: the root cause with file:line or the system evidence, what each candidate's evidence showed, whether re-adding the widget changed anything, the proposed fix and the failing check, the large-widget acceptance results you could run, the report commit SHA. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
