---
phase: 1
title: "App file rename"
status: pending
priority: P1
effort: "4h"
dependencies: [5, 6]
---

# Phase 1: App file rename

## Context

Operator decision D5: Login Items must read "What's up". The self-check found it reads "OSWidget" in both
"Open at Login" and "Allow in Background", and `sfltool dumpbtm` reports Name `OSWidget`, taken from the
file name `OSWidget.app`; `CFBundleDisplayName` "What's up" does not reach it
([self-check](../261130-1152-whats-up-redesign/reports/acceptance-261130-self-check.md),
[MacBook pass](../261130-1152-whats-up-redesign/reports/acceptance-261130-macbook-pass.md)).

Today `apps/macos/project.yml` has no `PRODUCT_NAME`, so XcodeGen uses the target name `OSWidget`.
`App/Info.plist` reads `CFBundleExecutable` from `$(EXECUTABLE_NAME)`. `LaunchAtLogin.enableOnFirstLaunch`
registers `SMAppService.mainApp` once and then never again (`launchAtLoginConfigured`), so a moved bundle
would keep the old record.

## Requirements

- The built and installed bundle is `What's up.app`. Bundle ids, App Group, Keychain service, module
  `OSWidget`, targets, scheme and the extension `OSWidgetWidget.appex` keep their names.
- The executable and process stay `OSWidget`, so `pgrep -x OSWidget`, the log predicate
  `process BEGINSWITH "OSWidget"` and the log fixtures keep working.
- Migration on an installed Mac: the old `/Applications/OSWidget.app` is gone, LaunchServices and
  `pluginkit` know only the new path, there is one login item named "What's up" at the new path, the token,
  settings and `store.json` survive, and no widget extension is duplicated.
- The user's own login-item choice is kept: someone who turned "Mở khi đăng nhập" off stays off after a move.
- Docs and scripts name the new path; quoting survives the apostrophe.

## Files

Owns:
- `apps/macos/project.yml`
- `apps/macos/App/LaunchAtLogin.swift`
- Create `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Config/LoginItemMigration.swift`
- Create `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/LoginItemMigrationTests.swift`
- `docs/setup-guide.md` (section 1), `docs/architecture.md` (the widget target line that says the extension
  is embedded in app `OSWidget`), `apps/macos/README.md` (opening paragraph)
- `scripts/acceptance-widget.sh` (installed paths, `large-draw` default SINCE, the "open the app" prompts,
  preflight)
- `scripts/acceptance-menu-bar.sh`: only the "start /Applications/OSWidget.app" warning line, after phase 6
  has merged

Does not touch `scripts/testdata/widget-log-sample.ndjson`: its `processImagePath` is fixture data and no
script reads it.

## Steps

1. **Evidence spike, no install.** Add to the `OSWidget` target's `settings.base`:
   `PRODUCT_NAME: "What's up"`, `PRODUCT_MODULE_NAME: OSWidget`, `EXECUTABLE_NAME: OSWidget`. Run
   `xcodegen generate` and a compile-only Debug build to a temp derived-data dir
   (`CODE_SIGNING_ALLOWED=NO`). Record in the report: the product path, `CFBundleExecutable`,
   `Contents/MacOS/` listing, `CFBundleName`, the `.appex` path and bundle id, and that the scheme is still
   `OSWidget`. If `EXECUTABLE_NAME` is not honoured, drop it, let the executable be `What's up`, and change
   every `pgrep -x OSWidget` and the log predicate to the new process name instead; say which in the report.
   Delete the derived data.
2. **Test first.** `LoginItemMigrationTests` for a pure decision
   `LoginItemMigration.action(configured:storedPath:currentPath:userChoice:)` returning `none`,
   `registerFirstLaunch` or `reregister`:
   - not configured → `registerFirstLaunch` (today's behaviour);
   - configured, stored path equals current → `none`;
   - configured, no stored path (an install from before this change) and no recorded choice → `reregister`;
   - configured, stored path differs, choice on or unknown → `reregister`;
   - configured, stored path differs, choice off → `none` (the path is still recorded).
   It fails today: the type does not exist.
3. **Implement** `LoginItemMigration` in OSWidgetKit and use it from `LaunchAtLogin`: store
   `launchAtLoginPath` (the bundle path at the last registration) and `launchAtLoginChoice` (set by
   `setEnabled`, which the menu toggle already calls). `reregister` runs `unregister()` then `register()`,
   ignores an unregister error, and logs `login.migrate from=<old|none> status=<status>` (paths are not
   secret but log only whether they differ). Keep the call site in `MenuBarController` unchanged.
4. **Docs.** Setup guide section 1: the build output `What's up.app`; the install block quits by bundle id
   (`pgrep -x OSWidget >/dev/null && osascript -e 'tell application id "local.oswidget.app" to quit'`),
   unregisters and removes the old path (`lsregister -u /Applications/OSWidget.app`, `rm -rf`), then removes,
   copies and opens `"/Applications/What's up.app"`, keeps `pkill -x OSWidgetWidget`; the verify block and the
   expected `pluginkit` path; the "Thêm widget" paragraph says Login Items and the app file read "What's up"
   while the process stays `OSWidget`; the "Gỡ widget trùng" example path. README opening paragraph and the
   architecture line likewise. Quote every path containing the apostrophe.
5. **Scripts.** `acceptance-widget.sh`: the installed `.appex` path, the `large-draw` default SINCE and its
   "not installed" message, the "open the app" prompt; preflight also FAILs when `/Applications/OSWidget.app`
   exists or `pluginkit` lists more than one plug-in. After phase 6 merges, `acceptance-menu-bar.sh` line
   with the start warning. `bash -n` both.
6. **Migration on the MacBook** (after phase 5 has recorded its baseline). Back up
   `/Applications/OSWidget.app` with `ditto` to the session scratchpad. Record `sfltool dumpbtm` lines for
   `local.oswidget` (no other apps' entries in the report), `pluginkit -m -v -i local.oswidget.app.widget`,
   and the Login Items names through AX. Build Release and install with the new setup-guide block exactly.
   Record the same three again, plus the `login.migrate` and `sync.applied` log lines, and
   `scripts/acceptance-widget.sh preflight` and `large-draw`.
7. If a stale `OSWidget` login item remains, stop and report to the supervisor (plan question 2); do not
   run `sfltool resetbtm`, which resets every app's items.

## Validation

- `swift test` passes, including `LoginItemMigrationTests`.
- The plan's rename success criteria: product layout, `/Applications` contents, one `pluginkit` line, one
  BTM item named "What's up", Login Items via AX, sync without prompting, preflight and `large-draw` exit 0.
- `grep -rn 'OSWidget\.app' docs/setup-guide.md docs/architecture.md apps/macos/README.md scripts/*.sh`
  only matches the old-path removal lines and the preflight check.
- Report: `plans/261201-1100-whats-up-follow-ups/reports/cook-<date>-app-file-rename.md`.

## Risks

- Background Task Management may key the record by path, by bundle id, or cache the name; unregister then
  register covers both, but evidence decides. A failed register can return `requiresApproval` and open
  System Settings; the report records it.
- The Keychain ACL follows the code signature's designated requirement (bundle id and team), not the path,
  so no prompt is expected; if macOS asks, record it and do not type anything into the dialog.
- Desktop widgets placed from the old path may need re-adding (plan question 3).
- The apostrophe breaks unquoted shell paths; every new path is quoted and `bash -n` alone does not prove
  it, so step 6 runs the real install block.

## Rollback

Quit the app, `lsregister -u "/Applications/What's up.app"`, remove it, `ditto` the backup back to
`/Applications/OSWidget.app`, `pkill -x OSWidgetWidget`, open it, and revert the branch. The token and data
were never moved, so they need nothing.
