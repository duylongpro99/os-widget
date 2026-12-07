# Code review: Sẻ sparrow icon (`feat/sparrow-icon`, uncommitted)

## Scope
- Files: 28 tracked (657+/791-), plus untracked `SparrowAnimation.swift`, `scripts/render-app-icon.swift`, `App/Assets.xcassets/**/Contents.json`
- Spec: `plans/261207-0320-sparrow-icon/plan.md`, phases 1-3
- Checks run: `swift test` (498 tests pass). Three scratch harnesses outside the repo, linked against `OSWidgetKit`:
  (a) sampled the dot's clear disc against the silhouette in every animation frame with `showsBadge: true`;
  (b) rendered `SparrowShape` with `ImageRenderer` and read pixel alpha;
  (c) copied the `SparrowIconRenderer.draw` sequence into an `NSImage` drawing handler drawn over an opaque red backdrop.

## Contracts verified (no defect)
- `MenuBarIconState` priority: only doc comments changed.
- 30 fps, duration ≤ 2 s (idle 0.3, new 1.4, unread 0.4, quiet 1.3, offline 1.5, attention 0.72), last frame equals the rest pose: the sampler overwrites the last frame with `ending` (`SparrowAnimation.swift:151`), and the tests cover this.
- The duplicate 0.3 s keyframe in quiet is handled correctly. At t = 0.3 the index advances to the `zMark = 0` key. The 1.3 → 1.31 key pair falls on the dropped tail frame, so the "z" ends with alpha 0 and is then replaced by the rest pose.
- Reduce Motion: the animator logic is unchanged apart from type names.
- Renderer drawing order (harness c): an offline pose with the dot gives body = 50 % black over red, eye = red showing through (the `.clear` cut stays inside the transparency layer), dot = full black. The ring area shows the backdrop, so the badge `.clear` did not punch through the destination. Setting alpha before `beginTransparencyLayer` dims the bird as one layer, as intended.
- `SparrowShape` (harness b): offline body alpha is 128 (0.5, not double-applied 0.25), and the eye cut has alpha 0, so `destinationOut` inside `drawLayer` works.
- Transforms: mirror around x = 11, then tilt around (11, 22), then offset. Feet use `min(bodyOffset, 0)`, so they stay down in quiet (tested).
- Widgets: `WidgetSparrow` is the only widget use, and it carries `.widgetAccentable()`. `auroraInk` is injected by `AuroraWidget` above both the small overlay and `AuroraHeader`, so it never falls back to the default value.
- Menu bar: 22 pt capped by `NSStatusBar.system.thickness`, `isTemplate`, and `imageScaling = .scaleNone` are all set.

## Findings (ranked)

### 1. Medium: untracked files required by the build; unrelated untracked files in the tree
`SparrowAnimation.swift`, `scripts/render-app-icon.swift` and `App/Assets.xcassets/` are untracked (`??`).

**Failure scenario:** someone commits with `git commit -a` or stages only `M`/`RM` entries. `MenuBarIconAnimator`, `SparrowShape` and the tests reference `SparrowAnimation`, so the package and the app fail to compile. Separately, `project.yml` now sets `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` with no catalog, so the asset compile step fails.

The tree also holds unrelated untracked work (`docs/design/`, `docs/tickets/`, `docs/ticket-tpl.md`, `docs/web-design-system.md`, `todo.md`) that must not ride along.

**Fix:** `git add` exactly the three paths above together with the tracked changes, and leave the others out.

### 2. Medium: unrelated `.gitignore` change (scope drift)
`.gitignore:20-21` adds `.claude/*` and `.agentkit`. This change is not in the plan and has nothing to do with the icon. 1,878 files under `.claude/` are tracked today; they stay tracked, but every new file under `.claude/` becomes silently ignored. That includes new rules, agents, and the project-scope agent memory that is meant to be shared through version control.

**Failure scenario:** a new rule file is added later, never gets committed, and the other machine never sees it.

**Fix:** drop these two lines from this branch. If they are wanted, put them in their own commit with an explicit decision.

### 3. Low-Medium: attention shake with unread items cuts into the bird's crown
`SparrowAnimation.swift:84-87` (tilt keyframes) together with `SparrowGeometry.swift:30-40` (dot centre (4.6, 4.8), clear radius 3.9).

When tilted ≤ about −4.5° around the feet, the body centre swings up and to the left. At −10° it sits at (9.52, 13.63), 10.11 from the dot centre. That leaves a body edge distance of 3.51, which is less than the 3.9 clear radius.

Harness (a) found 6 of the 23 attention frames where the ring clears part of the body: frames 2, 3, 4, 5, 13 and 14, at tilts −5.6, −8.3, −8.4, −4.5, −5.4 and −4.5. The deepest point is 3.61 from the dot centre, so the bite is about 0.29 grid units, roughly 0.27 pt or 0.5 px at @2x.

**Failure scenario:** the token expires while items are unread. The attention shake plays, and the top-left of the bird's head flickers a small notch on each leftward swing. All other states had zero hits.

**Test gap:** `SparrowGeometryTests.swift:33-44` is titled "...whenever the dot shows...", but it only checks rest poses and `.new` frames. The `everyPose` helper (line 24) already exists and is not used here.

**Fix:**
- Iterate `everyPose.filter { $0.badgeScale > 0 }` in that test.
- Then do one of the following:
  - clamp the leftward tilt (for example the first key −10 → −4, mirroring the swing to the right);
  - move the dot slightly up and left (for example (4.3, 4.5); the grid test will tell whether it still fits);
  - or declare this deliberate and rename the test.

### 4. Low: shake and hop peaks are never sampled, so the amplitude is below spec
Keyframes at 0.12 s, 0.28 s and 0.18 s / 0.63 s do not fall on the 1/30 s grid. The sampled peaks are:
- tilt −8.4° and +7.4° (spec: ±10°);
- hop −2.41 (spec: 2.6, `hopHeight`).

Tests pass because their thresholds are loose (`< -5`, `> 5`, `bodyOffset < -2`). This is a fidelity issue against the demo, not a crash.

**Fix:** put peak keys on frame times: 0.1 / 0.2667 / 0.4333 / 0.6 for the shake, and 0.1667 / 0.6333 for the hops. Alternatively, accept the lower amplitude and note it in the plan.

### 5. Low: test brittleness and weak assertions
- `SparrowGeometryTests.swift:115-116` reads the feet and body by array position (`silhouette(for:)[3]`, `[0]`). A reorder of `silhouette` breaks the test, or worse, makes it compare the wrong parts. Consider returning a small struct or adding a dedicated `feet(for:)` accessor.
- `cutoutsSitInsideTheBody` (`:87-99`) checks only four bbox edge midpoints, and only in rest poses. It would not catch a wing cut that pokes out between those points or during an animation frame. It is acceptable as a smoke test, but it is weaker than its name suggests.
- `offlineTurnsBothWaysOnceAndRestsDimmed` asserts `badgeScale == 1` on poses. It does not prove the dot is drawn at full strength, which is a renderer property. Harness (c) shows the renderer is correct, but no test in the repo guards it.

## Not reported (accepted as deliberate per brief)
- "!" does not tilt.
- Clear ring capped at full dot size.
- "z" drift ends at its design position.
- Dot hidden while hopping.

## Metrics
- Tests: 498 pass. Type check: package and app build clean, as reported by the lead; the package was re-verified via `swift test`.
- `grep -rln Peek apps/macos` (excluding xcodeproj): no hits.

## Unresolved questions
- Is the attention-shake crown notch (finding 3) acceptable visually, or should the tilt or the dot move?
- Was the `.gitignore` `.claude/*` line intentional for another reason?

Status: DONE_WITH_CONCERNS
Summary: The drawing order, blend modes, transforms, sampler and widget wiring are correct, and I checked this with off-screen renders. The main risks are untracked files the build depends on, an unrelated `.gitignore` change, and a sub-pixel ring cut into the bird during the attention shake with unread items, which the badge-ring test misses because it skips those frames.
