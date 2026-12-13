# Follow-ups — Local reminders

- flaky tests under load: one branch run of swift test reported 3 issues at load average ~41 and passed 4 times after; test names not captured (from local-reminders-p02-review, 2026-12-02)
- popup key collision: a future server kind named "reminder" would share the local reminders' popup toggle (from local-reminders-p02-review, 2026-12-02)
- spike leftover: ~/Library/Containers/local.spike.idle (32 KB metadata file) remains because macOS does not let Terminal delete it; the operator can delete it in Finder (from local-reminders-p01-cook, 2026-12-02)
- stale LaunchServices entries: lsregister still lists an old Debug/OSWidget.app under another session's scratchpad (from local-reminders-p03-review, 2026-12-02)
- Settings dark mode: in offscreen renders a selected weekday is hard to tell from an unselected one when the window is not key; p04 checks it with a key window (from local-reminders-p03-review, 2026-12-02)
- signing-password-prompts: codesign asks for the login keychain password on every build because the Apple Development key's partition list lacks `apple:`; a one-time `security set-key-partition-list` would end it; the operator chose to keep it as is (D6). Details in reports/signing-password-prompts-advise.txt (from the operator, 2026-12-02)
- widget markdown: the widget's compact card prints a reminder's markdown source as is (for example **20 giây**); existing behaviour of CompactCardView.detail (from reminder-popup-fixes-cook, 2026-12-02)
- popup announcement race: PopupController.observeAnnouncements can still miss an announcement when a sync round and a reminder fire land in the same turn; existing and rare (from reminder-popup-fixes-review, 2026-12-02)

- Optional self-heal for a lost unlock notice: read the session lock state on each tick (CGSessionCopyCurrentDictionary) and clear a lingering screenLocked; unverified inside App Sandbox (plans/reports/debug-261202-interval-reminder-stall.md). Not needed today: no lost notice was observed.

- A newly enabled interval reminder can fire up to one tick (30 s) early: its count starts at 0 but the next tick adds the whole span since the previous tick (ActiveUseClock.swift:57, :89, :135-140; plans/261201-1150-local-reminders/reports/acceptance.md "Quan sát thêm"). Small against real intervals; not fixed.

## After the follow-ups session (2026-12-03 07:11)
- Fixed and merged in 0d8cd2d: early first fire, popup announcement race, widget markdown, popup key collision (with migration), weekday contrast, lost-unlock defence, 105 stale LaunchServices entries removed.
- Still open: tests under load (not reproduced in 15 full runs); 47 scratch builds of other sessions still registered in LaunchServices (their bundles exist); ~/Library/Containers/local.spike.idle and ~/Library/Containers/local.probe.sessionlock (operator deletes in Finder); codesign keychain prompt (kept by decision); main is 10 commits ahead of origin (not pushed); rolling back to a backup build would ignore reminders_enabled.
