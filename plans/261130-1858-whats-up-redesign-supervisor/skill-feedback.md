# Skill feedback (roadmap-supervisor)

- A Mac that sleeps stops worker sessions mid-turn with "API Error: Your computer went to sleep"; the monitoring loop has no rule for it. Suggest: a brief line asking long on-device sessions to run `caffeinate -i -w <their pid>`, and a rule to nudge a session whose last line is that error.
- `supervisor-check.sh accept` fails when other verified sessions committed straight to main after the verified head; the fix (`--also` for each) is printed, but the docs could say to list every direct-to-main commit of already-reported sessions up front.
- Accept for an extra item (p09-fixes, p09-large-widget) inside a phase works, but the skill does not say how to name such items; a short naming rule would help.
- My mistake: one turn ran `pmset -g log` without a limit and timed out 120 s; read only bounded logs in the supervisor.
- Follow-ups run (2026-12-01): reopening supervision in the same folder after Finish has no documented path; I re-ran `pending-watch.sh init` and added a second source line to Config. A short "Reopen" section would help.
- `supervisor-check.sh accept --running` takes SHAs, not session names; I passed a session name once. The usage line says <sha> but a clearer error ("expects a commit SHA") would save a round.
- A worker blocked by a locked screen (codesign SecurityAgent prompt) needed an operator action; briefs for on-device sessions could tell them to check `ioreg ... CGSSessionScreenIsLocked` before a Release build.
- Usage limits: a session hit the 5-hour limit mid-task; the monitoring loop has no rule for "usage limit reached, continuing at HH:MM"; I asked the operator (D7) and nudged the session after the reset.
