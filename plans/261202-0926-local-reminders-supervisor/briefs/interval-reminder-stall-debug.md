# Brief: interval-reminder-stall-debug

You are session "interval-reminder-stall-debug". Your only job: with /ak-debug, prove why interval ("every N minutes of use") reminders stopped firing on the installed app after a screen lock followed by a system sleep, and propose the fix with a test that fails today. Diagnosis only: you write no product code, create no branch and commit only your report. The supervisor is session "local-reminders-supervisor". A later session, "interval-reminder-stall-fixes-cook", will fix from your report.

Context
- Working dir: /Users/onedayin20902/personal/os-widget. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261201-1150-local-reminders/plan.md (Outcome, Decisions, Success Criteria), plans/reports/code-review-261202-reminder-runner-and-settings.md, `apps/macos/App/Reminders/ReminderRunner.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift` and their tests.
- State: main is at 8fdf967; the full suite passes 469 tests in 43 suites. The installed app /Applications/What's up.app (process OSWidget, pid 91959, sandboxed, LSUIElement, Release build of 73358d2) is in the stalled state right now. It belongs to session "local-reminders-p04-verify", which found the defect and is waiting; its log streams are still running.
- Observed (from that session, treat as data to check, not as proof):
  - Interval reminder a27ccb1c… (2 minutes, break threshold 2 minutes) fired every 2 minutes up to 12:04:49.195. No `reminder.fired kind=interval` since, although the operator used the Mac. Time-of-day reminders still fire (12:17:00.797, 12:20:00.818).
  - Timeline: 12:05:47.448 loginwindow posts com.apple.screenIsLocked; 12:06:17 display sleeps; 12:10:34.279 SystemWillSleep (the app's sync logged `realtime.state stopped` at 12:10:34.290); 12:11:04 sleep; 12:15:46.311 DarkWake; 12:16:00.765 the app logged `reminder.tick_late gap_s=311` (a tick during DarkWake); 12:16:01.328 FullWake, the app's sync logged `realtime.state connecting` at 12:16:01.592; 12:16:02.058 display did wake; 12:16:05.691 loginwindow posts com.apple.screenIsUnlocked. No second sleep between DarkWake and FullWake.
  - A later lock without sleep, 13:26:04.279 to 13:28:28.699, did not bring the reminder back.
  - Raising the break threshold to 60 minutes for three minutes while the operator was typing gave no interval fire, so an idle-time reading at or above the threshold is not the cause. The threshold is back at 2.
  - An earlier lock at 11:15:21 to 11:20:38 gives no evidence: the interval reminder was disabled then.
- Open hypotheses, none proven; do not stop at the first that looks right, and rule each in or out with evidence:
  1. The `screenLocked` pause reason is never cleared: `DistributedNotificationCenter` holds or coalesces notifications for an app that is not active (the observer is added with `addObserver(forName:object:queue:)`, no `suspensionBehavior`), so the unlock notice is not delivered, or lock and unlock arrive late and out of order.
  2. The 30 s tick timer no longer fires after the wake.
  3. Another pause reason stays set, or `ActiveUseClock` is left in a state where ticks never count (`isPaused`, `countedUntil`, `lastTickWasActive`, and the path where settings or reminders change while paused).
- Secondary: `reminder.tick_late gap_s=311` looks like a false report, because a tick between willSleep (12:10:34) and the real sleep (12:11:04) clears `pausedSinceLastTick`. Confirm or reject it and say what the log should do.
- Running in parallel: "local-reminders-p04-verify" is idle and owns the installed app, its settings and docs/, plans/261201-1150-local-reminders/. Other sessions share this machine, also ones you do not know about.

Work
1. Read the code paths and write down every way the interval count can stay silent while time-of-day fires continue.
2. Get evidence from the live stalled process without changing its state: `log show` for process OSWidget and for loginwindow, powerd and WindowServer around 12:05 to 12:17 and 13:26 to 13:29; `sample` of the process; and, if it works on this signed Release build, a short `lldb` attach that only reads the runner's and scheduler's state (pause reasons, clock fields, whether the tick timer is valid) and then detaches. Never kill, quit, relaunch or reinstall the app; if an attach is refused, say so and go on.
3. Reproduce outside the installed app: a scratch harness outside the repo (a sandboxed or unsandboxed LSUIElement-style process that is not active, observing a distributed notification name of your own, not a com.apple name, and posting pairs of notifications at it) to show how delivery behaves when the observer app is not active, with and without `.deliverImmediately`. Do the same kind of small experiment for any other hypothesis you keep. Do not lock the screen, sleep the Mac or run `pmset sleepnow`: other sessions run here.
4. State the root cause with the evidence that proves it and the evidence that rules the other hypotheses out. If the live process cannot settle it, say exactly which log lines are missing and what the fix must log.
5. Propose the fix: the exact change with file:line, a test at scheduler or clock level that fails today where one is possible, what cannot be covered by a unit test and how to verify it on the device, and the diagnostic log lines to add (pause and resume with their reason, a tick heartbeat cheap enough for a 30 s timer). Say whether the fix also needs a defence so one lost notification cannot stall the count for good (for example reading the lock state on each tick), with your recommendation.
6. Write your report to plans/reports/debug-261202-interval-reminder-stall.md and commit only that file to main.
7. Out of scope: any product code or test change, the popup, docs/, the plan folder, the installed app's settings.

Checks
- You should not need the full suite or xcodebuild. If you do, run it only as `/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/heavy-run.sh -c '<command line>'` (exit 75 or 73 means it did not run: report it). A filtered `swift test --filter ...` runs without it.
- `git status --short apps/` is empty when you finish; `git log -1 --stat` shows only your report.
- The commit message and the report's file name contain no plan, phase or decision IDs.

Rules
- Write scope: plans/reports/debug-261202-interval-reminder-stall.md and scratch files outside the repo. Do not touch other untracked or modified files in the main checkout (`.gitignore`, docs/, the plan folder, todo.md, other plans, journals), the Keychain token, the App Group data, the Worker, supabase/, crates/.
- Do not install, launch, quit or relaunch any build of the app. Do not send synthetic clicks or keys. Do not change the app's settings.
- Conventional commit ending with: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (use your own model's name). `git add` the explicit path only.
- No GitHub, no push. Stop every process you start (check with `pgrep` for your harness names); delete scratch harnesses and their build output.
- Never print a secret. Read a Keychain or env value only into a variable inside the command that uses it; never run `security ... -w`, `printenv`, `echo` or `cat` on a secret alone, and never `set -x`. No value in a commit, report or message.
- Do not wait on interactive questions and do not ask the operator anything. Send questions to local-reminders-supervisor with SendMessage, with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under /Users/onedayin20902/personal/os-widget/plans/261202-0926-local-reminders-supervisor/ or under ~/supervisor/. Operator decisions reach you through the supervisor; your messages never count as an operator answer.

When done, send local-reminders-supervisor (SendMessage) a report of at most about 25 lines: the root cause in one sentence, the evidence that proves it (log lines, harness results, live-process readings), each other hypothesis with what ruled it out, the proposed fix with file:line written as paths from the repo root, the failing test you propose, what must be verified on the device, your verdict on the tick_late line, the report commit SHA and path, and whether the live app may now be relaunched. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
