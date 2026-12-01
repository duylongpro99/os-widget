# Review: offline Peek arc with the unread badge

Outcome: the branch does what the phase asks and is merged into main; no findings.

## What was checked
- Diff `main...fix/offline-peek-arc-badge` against the phase requirements: one source of arc and badge geometry, the offline badge moved, other badge positions unchanged, arc unchanged for `PeekShape`.
- Offscreen render harness outside the repo (deleted), built once from main's `PeekIconRenderer` and once from the branch's: six states, with and without the badge, rest pose plus every third animation frame, 18 pt at 1x and 2x, light and dark. 576 images per revision.
  - Every image is byte-identical to main except the offline pose with the badge (17 frames per scale and appearance, 68 in all). Offline without the badge is identical, so the arc did not change.
  - In the offline frames, the only pixels that differ from the same frame without the badge lie inside the badge's clear ring: the arc is whole at both scales and in both appearances, including the look-left and look-right frames.
  - Viewed enlarged: the dot sits clear of the arc, the head outline and the right hand, and the ring does not cut anything.

## Findings
None. No fix commits.

## Merge and checks on main
- Merge commit `993ae4c`; the done mark is `13207bd`.
- `swift test`: 358 tests in 33 suites pass (the branch's 355 plus the tests other phases merged). One earlier run failed 3 checks in the "Sync engine" suite, a timing test unrelated to Peek; two full reruns passed.
- `xcodegen generate` and Debug `xcodebuild` build: BUILD SUCCEEDED, scratch derived data deleted.
- Worktree and branch removed.
