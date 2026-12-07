---
phase: 4
title: "App icon"
status: done
priority: P2
effort: "2h"
dependencies: [1]
---
<!-- Updated: Validation Session 1 - the user asked for a Sẻ app icon in this plan -->

# Phase 4: App icon

## Goal
Give What's up its first app icon: Sẻ in dark ink on a soft Aurora gradient squircle, as in the demo's app icon. It shows in Finder, System Settings, Login Items and the "About" panel.

## Files to Create / Modify
- Create: `apps/macos/App/Assets.xcassets/Contents.json`
- Create: `apps/macos/App/Assets.xcassets/AppIcon.appiconset/` (`Contents.json` and the ten macOS PNGs: 16, 32, 128, 256 and 512 pt, each at @1x and @2x)
- Create: `scripts/render-app-icon.swift` (next to the other repo scripts), a small script that draws the icon from `SparrowGeometry` and writes the PNGs, so the icon can be redrawn when the geometry changes. Run it with `swiftc` together with `SparrowGeometry.swift` (it imports only CoreGraphics and ImageIO), so the script and the app share one geometry
- Modify: `apps/macos/project.yml` (set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` on the app target), then regenerate with `xcodegen`

## Tasks & Steps
1. Pick one fixed palette for the icon, because an app icon cannot change by time slot. Use "Trà xanh" (`#d6e2bf`, `#a9c8a4`, `#7fae9f`), the palette of the Sẻ card in the demo, and record the choice in the script.
2. The script draws, for each size: the macOS squircle (a rounded rect at 22.5 % corner radius inside the standard 824/1024 safe area with the system margin), a radial mesh of the three stops, a faint inner highlight, then Sẻ in `#1f2430` in the idle pose, centred at about 60 % of the squircle, with the eye and wing cut out so the gradient shows through.
3. At 16 and 32 px, drop the feet and thicken the wing cut so the bird stays legible. Check this from the renders, not by assumption.
4. Write the PNGs and `Contents.json`, add the catalog to the app target through `project.yml`, regenerate, and build.

## Verification
- The build succeeds and `Contents/Resources/AppIcon.icns` exists in the built app.
- `qlmanage -t` (or `sips`) thumbnails of the built app at 512 and 32 px, viewed side by side with the demo, look like the demo's app icon. Save them in the phase 5 render sheet.

## Risks
- The `.icns` can stay cached in Finder and Login Items after install. Run `touch` on the app bundle and restart the Dock or Finder before taking screenshots.
