# Skill feedback: roadmap-supervisor (os-widget M3–M5)

- Acceptance relays with popups that close in 30 s: the skill has no guidance for timing operator hand steps against a fixed producer schedule (cron card at :40). Two steps were lost to timeouts and to clicks outside the list; a "remind N minutes before, tell the operator to keep the pointer in the popup" pattern would have saved two rounds.
- Operator answers that did not match the log ("4 xong, 3 y, 4 y" with Wi-Fi never off; "2 y" at 15:58 with no pronounce.play): the skill says a worker message is not an operator answer, but not that an operator answer must be checked against evidence before it is relayed as PASS. Worth a line in the monitoring reference.
- supervisor-check accept failed on an untracked file the session did not create (.claude/settings.local.json.bak, dated before the session). The FAIL text could say to check the file's age and owner before treating it as the session's.
- Dispatch to the wrong pane once (wC:pO1 instead of the printed wC:pN0): my mistake; the skill already says to parse the printed ID.
- The repo hook that blocks Build/ paths turned every install into an operator action; the skill could note that installs blocked by hooks become operator actions, never config edits.
