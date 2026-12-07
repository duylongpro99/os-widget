# Cook report: Sẻ replaces Peek

Plan: `plans/261207-0320-sparrow-icon/plan.md`. Branch `feat/sparrow-icon` (from `main`). Not committed.

## Result

Sẻ, the filled sparrow with cut-out eye and wing, now appears everywhere Peek did: the 22 pt menu bar icon in all six states with their animations, the popup band, the list header, the detail window and both widgets. The app has its first icon, Sẻ on the "Trà xanh" gradient. The Release build is installed in `/Applications` and running.

## Evidence

- `swift test` in `apps/macos/OSWidgetKit`: 498 tests pass. The Peek tests are replaced by Sẻ tests for the same rules: hops, chirp, turn and dim, shake, the "z", the dot's ring in every frame that shows the dot, and every part inside the 24 grid in every frame.
- `xcodebuild` Debug and Release both succeed. The installed app is signed, has `AppIcon.icns` and has one widget plug-in.
- `grep Peek` finds nothing in `apps/macos`, `docs/prd.md`, `docs/architecture.md` or `scripts`.
- Render sheet: `plans/reports/design-261207-1110-sparrow-renders.html`. It has the menu bar renders at 22 and 18 pt (@1x and @2x, light and dark) next to the demo's own drawing, the colour shape on all five palettes in both appearances, the three items widget sizes in four states, the vocab widget, the installed app icon at 256, 32 and 16 px, and the real menu bar.
- Real menu bar: the bar is 30 pt and the status item spans y 2–26. Sẻ draws from y 5 to 23, so it touches neither edge and is the tallest icon in the row. The size stays at 22 pt.

## Review

A code-reviewer pass is in `plans/reports/code-reviewer-261207-1115-sparrow-icon-review.md`. It confirmed the drawing order, the blend modes, the transforms, the keyframe sampling and the widget wiring. Fixed after the review:

- During the attention shake with unread items, the dot's ring cut about 0.3 grid units into the head. The dot moved from (4.6, 4.8) to (4.2, 4.4). The ring test now covers every frame, and it fails at the old position.
- The shake and hop peaks now fall on frame times, so ±10° and the full 2.6 hop are drawn. The tests check the exact peak values.
- `silhouette(for:)` documents the order of its parts, which the tests rely on.

Not changed: the `.gitignore` edit (`.claude/*`, `.agentkit`) was already in the working tree before this work and does not belong to it.

## For the commit

Besides the modified and renamed files, the commit needs these untracked files: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/MenuBar/SparrowAnimation.swift`, `apps/macos/App/Assets.xcassets/` and `scripts/render-app-icon.swift`. Leave out `.gitignore`, `docs/design/`, `docs/tickets/`, `docs/ticket-tpl.md`, `docs/web-design-system.md` and `todo.md`.

## Limits

- The off-screen renderer leaves `Link` content out (the yellow blocks in the medium and large widget renders), so widget titles were not seen in renders.
- The dimmed and accented widget modes were not rendered, because `widgetRenderingMode` cannot be set outside WidgetKit. The bird carries `widgetAccentable` and the widget's ink.
- No unread test item was created on the server. The unread state was seen in the real menu bar from real unread items.
- Backup of the app installed before this work (Dec 3 build): `/var/folders/0n/9rp1_nfn2yv4stdvyz6tzx_r0000gn/T/tmp.KrbYFHrLuQ/What's up.app`. It is a temp folder, so the system may clear it after a restart.

## Unresolved questions

- Does Sẻ look right in the menu bar on the MacBook? Only a person can judge that.
