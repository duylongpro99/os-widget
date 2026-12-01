# Cook report: vocab widget Peek pose

## Outcome

The vocab widget's Peek now follows the vocab item it shows: `offline` without a snapshot, `quiet` without a
vocab item, `unread` when the latest vocab item is unread, `idle` when it is read, whatever the other items'
unread count. The items widget keeps its rule.

## Changes

- `OSWidgetKit/Sources/OSWidgetKit/Widget/PeekMood.swift` (new): `PeekMood` moved here as a public enum, with the
  unchanged `pose(for:)` and the new `vocabPose(for:)`.
- `Widget/ItemsWidgetView.swift`: the moved enum removed.
- `Widget/VocabWidgetView.swift`: the header uses `PeekMood.vocabPose(for:)`.
- `OSWidgetKitTests/PeekMoodTests.swift` (new): 4 items-rule cases and 4 vocab cases, including a read word with
  three other unread items (`idle`) and an unread word with everything else read (`unread`).

## Test first

Before the change the test target did not compile (`PeekMood` was outside the package and `vocabPose` did not
exist); with the shared rule the read-word case would also have returned `unread`. After the change all 8 cases pass.

## Render check

A scratch SwiftUI `ImageRenderer` package outside the repo compiled copies of the widget sources and drew
`VocabWidgetContent` small and medium, light scheme. Read word with three other unread items: Peek resting with
round open eyes. Unread word: Peek with happy curved eyes. The medium images were viewed; the small ones were
rendered without error but not inspected. The harness and images were deleted.

## Timeline reload

`WidgetReloader` offers every kind in `WidgetKind.all` (items and vocab) whenever the `WidgetSnapshot` differs.
The snapshot carries `latestVocab` with its `readAt`, so a read-state change on the vocab item changes the
snapshot and reloads the vocab widget; both widgets use the same `ItemsProvider`. No timeline change needed.

## Validation

- `swift test` in `apps/macos/OSWidgetKit`: 366 tests in 34 suites, 0 failures (the brief gave 351 for earlier main; this
  branch adds 8 tests in `PeekMoodTests`, and main already carried more tests from the merged phases).
- `xcodegen generate` and Debug `xcodebuild` (scratch derived data, deleted): BUILD SUCCEEDED.
- `pluginkit -m -v -i local.oswidget.app.widget`: one line, the installed app; no duplicate registered.
- The installed app and the app group were not touched.
