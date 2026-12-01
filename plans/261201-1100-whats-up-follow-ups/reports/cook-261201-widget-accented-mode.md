# Widget accented mode: cook report

Branch `fix/widget-accented-pills`. In accented and vibrant modes "Đã đọc" is now a solid, accentable pill with
dark text, "Xem chi tiết" stays a faint 12% fill, and the row check mark is the filled primary-style symbol.
Full-colour values are unchanged.

## Changes

- `OSWidgetKit/.../Theme/AuroraInk.swift` (new): `AuroraInk` moved here and made public, next to `AuroraBackground`.
  New values: `strongPillAccentable`, `softPillAccentable`, `checkEmphasis` (`ControlEmphasis`), `checkSymbol`.
  Tinted modes: strong fill `Color.primary`, text on it `Color.black`, accentable; check is `.primary` with
  `checkmark.circle.fill`. Full colour keeps ink, ink 0.12, ink, base, base 0.38, secondary `checkmark.circle`.
- `Widget/ItemsWidgetView.swift`: struct removed; the two pills use `.widgetAccentable(...)` from the ink.
- `Widget/ItemRowActions.swift`: the check uses the ink's symbol, emphasis and accentable flag; the trash stays secondary
  and the button frame is unchanged, so the row layout does not change.
- `OSWidgetKit/Tests/.../AuroraInkTests.swift` (new): 3 tests.

## Test, fail before and pass after

With the struct moved and today's values, `strongPillDiffersFromSoftPillWhenTinted` and
`checkMarkIsNotSecondaryWhenTinted` failed (strong fill equal to soft fill, not accentable, secondary check);
`fullColorKeepsItsValues` passed. After the new values all three pass. `swift test`: 354 tests in 32 suites pass (351 before).

## Render check

Offscreen SwiftUI `ImageRenderer` harness outside the repo (a scratch package compiling copies of
`ItemsWidgetView`, `ItemRow`, `ItemRowActions` and `ItemIntents`, with the rendering mode injected through a test
environment key because `widgetRenderingMode` is read-only), medium and large at 344 x 160 and 344 x 344, accented,
vibrant, full colour light and dark. The renderer cannot apply the system's tint, so the dark-grey backdrop and white
primary only approximate the contrast. It draws `Link` content (titles, ages) as placeholders, so titles were not
visible; the ✓ shares the title's `.primary` style by construction.
- Accented: "Đã đọc" is a bright solid pill with dark text; "Xem chi tiết" is a dim pill; the ✓ is a filled bright
  circle; the trash is dim grey. Clearly distinct.
- Full colour light and dark: dark ink "Đã đọc" pill, faint "Xem chi tiết", outlined grey ✓, as before.
The harness and images were deleted. The real Monochrome desktop check is the on-device phase.

## Validation

- `swift test`: 354 tests, 32 suites, 0 failures.
- `xcodegen generate` and Debug `xcodebuild` (scratch derived data, deleted): BUILD SUCCEEDED.

## Unresolved

- The system's accent tint on the strong pill and the black text on it are unverified until the Monochrome desktop check.
