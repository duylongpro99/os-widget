---
phase: 3
title: "Colour shape and call sites"
status: done
priority: P1
effort: "2h"
dependencies: [1]
---

# Phase 3: Colour shape and call sites

## Goal
Replace `PeekShape` with `SparrowShape`, a SwiftUI view that draws Sẻ as a solid silhouette with transparent cut-outs, like the demo's app icon, and use it everywhere Peek appears in colour.

## Files to Create / Modify
- Rename and rewrite: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Theme/PeekShape.swift` → `SparrowShape.swift`
- Modify: `apps/macos/App/Popup/PopupContentView.swift` (greeting band, pose `.new`)
- Modify: `apps/macos/App/MenuBar/ItemListView.swift` (list header, `.unread` or `.idle`)
- Modify: `apps/macos/App/Detail/DetailWindowView.swift` (window header, `.idle`)
- Modify: `apps/macos/Widget/ItemsWidgetView.swift` (small widget corner and `AuroraHeader`)
- Modify: `apps/macos/Widget/VocabWidgetView.swift`, `apps/macos/Widget/ItemsWidget.swift`, `apps/macos/Widget/ItemsProvider.swift` (names and comments)

## Tasks & Steps
<!-- Updated: Validation Session 1 - solid silhouette confirmed by the user -->
1. `SparrowShape(pose:)` draws the rest pose of the matching menu bar state from `SparrowGeometry` in a `Canvas`. It fills the silhouette in a colour, by default the ink of the current appearance (`Palette.ink(for:)`), and cuts out the eye and the wing with `.destinationOut` inside a layer. A `tint` parameter lets a call site pick another colour. The marks ("z", "!", chirp marks) use the same colour. `SparrowShape.Pose` keeps the six cases.
2. Remove `FaceStyle`. The popup, list and window pass no style, because the silhouette sits on their palette backgrounds.
3. Small widget: Sẻ sits in the bottom-right corner with its feet on the edge, about 64 pt, instead of Peek's 92 pt rising from below. Tune the offset from a render.
4. Keep `.widgetAccentable()` on every widget use, so tinted and vibrant rendering modes still work.
5. Update the `#Preview` to show the six poses on two palettes.

## Verification
- `swift test` and the app build pass.
- Phase 4 renders the popup band, the list header, the detail window header and the three widget sizes, and reviews them.

## Risks
- A solid dark bird on the darker palettes may look heavy in dark mode. Light ink in dark mode follows `Palette.ink(for:)`, so check both appearances in phase 4.
