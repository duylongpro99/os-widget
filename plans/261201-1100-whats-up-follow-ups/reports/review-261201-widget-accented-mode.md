# Widget accented mode: review

Branch `fix/widget-accented-pills` (head `77182f5`, one commit) is reviewed, fixed and merged into main.
One real defect was found and fixed on the branch: in accented mode the "Đã đọc" label disappeared into its
pill. Full colour is unchanged apart from sub-perceptible anti-aliasing on the row check mark.

| Step | Commit |
|------|--------|
| Fix: cut the read pill's label out of its fill in tinted modes | `c9418a3` |
| Merge `--no-ff` into main | `e0fdf68` |
| Phase marked done (plan row, phase file) | `3a7ca5b` |

## Findings

1. **Fixed: "Đã đọc" label vanished in accented mode** (`apps/macos/Widget/ItemsWidgetView.swift`, `pill` and
   `HeroButtons`; `AuroraInk.swift` `onStrongFill`). The branch drew the label in `Color.black` on a solid
   `Color.primary` pill. Accented mode keeps only opacity, as the phase's own Risks section says, so a label
   at alpha 1 on a fill at alpha 1 becomes one plain tinted capsule. The alpha channel of the branch's
   accented render showed the label only as faint edge anti-aliasing. Fix: `AuroraInk` gains
   `strongPillCutsOutLabel` (true in accented and vibrant, false in full colour); the pill then draws its
   label with `.blendMode(.destinationOut)` inside a `.compositingGroup()`, so the label is a hole in the
   fill. The full-colour branch of `pill` keeps the exact modifier chain from main. `AuroraInkTests` checks
   the new flag in both mode groups.
2. **Accepted: full colour differs from main by anti-aliasing only.** Medium light and dark equal main pixel
   for pixel. Large light and dark differ in 134 and 200 pixels, all inside the row check-mark column
   (x 309–318 pt), with at most 3/255 and 5/255 per channel; the glyph's colour (93, 96, 104, α 176 light;
   177, 180, 184, α 176 dark) and its alpha peak equal main. The cause is the extra
   `foregroundStyle`/`widgetAccentable(false)` wrapper around the symbol; the nested `.secondary` does not
   dim it twice.
3. **Nit, not changed: `softPillAccentable` is always false.** The phase's test step asks for it explicitly,
   so it stays. The rest of the added public API (`AuroraInk`, `ControlEmphasis`, `checkEmphasis`,
   `checkSymbol`, the two accentable flags and the cut-out flag) is used by the widget and named for what it
   does.

## Render check

An offscreen `ImageRenderer` harness in the session scratch directory, outside the repo, built two packages:
main's sources (from `git archive main`) and the branch's, each with OSWidgetKit and copies of
`ItemsWidgetView`, `ItemRow`, `ItemRowActions`, `ItemIntents` and `ItemsProvider`, with
`widgetRenderingMode` replaced by an injectable environment key. It rendered `ItemsWidgetContent` medium
(344 × 160) and large (344 × 344) at 2× with `ItemsSamples.snapshot` on the ocean palette: full colour light
and dark, accented and vibrant. Because accented mode keeps only alpha, accented images were also reduced to
their alpha channel to approximate what the system draws.

- Accented after the fix: "Đã đọc" is a solid pill with the label cut out; "Xem chi tiết" is a faint pill
  with a solid label; the row check mark is a solid circle with the tick cut out and as opaque as the
  title; the trash stays dim. Row widths and title frames are unchanged (the only full-colour difference
  lies in the check column).
- The renderer draws `Link` content as placeholders, so titles are not visible in any image; the system's
  real tint is not applied. The Monochrome desktop check stays with the on-device phase.

The harness and images were deleted.

## Checks on main after the merge

- `cd apps/macos/OSWidgetKit && swift test`: 354 tests in 32 suites, 0 failures (branch: 354).
- `xcodegen generate` and Debug `xcodebuild` with fresh scratch derived data: BUILD SUCCEEDED; the derived
  data was deleted.
- Worktree `/Users/onedayin20902/personal/os-widget-widget-accented-pills` removed; branch deleted.

## Unresolved

- Whether the system honours the `destinationOut` cut-out inside an accentable group on the real
  Monochrome desktop is render-verified only; the on-device phase should look at "Đã đọc" in Monochrome.
