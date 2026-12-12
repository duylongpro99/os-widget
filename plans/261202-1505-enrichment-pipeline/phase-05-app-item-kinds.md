---
phase: 5
title: "App rendering of item kinds"
status: completed
priority: P1
effort: "6h"
dependencies: [1]
---

# Phase 5: App rendering of item kinds

## Goal

The macOS app shows phrase, idiom and collocation cards: no IPA line when there is none, a kind label where the POS goes, and long multi-word titles that wrap or truncate cleanly in popup, every widget size and the detail window.

## Context

- Decoder: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Model/VocabContent.swift:93-123` (returns `nil` without `ipa` or `pos`, so such a card is dropped today).
- Views: `Cards/VocabCardView.swift:60-105`, `Cards/Compact/CompactVocabView.swift:60-70`, `Cards/ItemDetailContent.swift:54` (`"(pos) gloss"`), previews `Cards/CardPreviews.swift`, widget `apps/macos/Widget/VocabWidgetView.swift`.
- Tests: `OSWidgetKitTests/VocabTests.swift`, `CompactCardTests.swift`, `WidgetSnapshotTests.swift`.

## Files

- Modify: the files above; add an idiom preview to `CardPreviews.swift`

## Tasks & Steps

1. [x] `VocabContent`: `kind` (unknown value → `word`), `ipa: String?`, `pos: String?`; required only for `word`, mirroring the envelope.
2. [x] Views: hide the IPA row when `nil`; label = `pos` if present, else the kind name (`cụm từ`, `thành ngữ`, `kết hợp từ` or the app's existing label language); detail line `"(label) gloss"`.
3. [x] Titles: check the longest fixture (200 characters) in each widget size and the popup; set line limits so nothing overflows.
4. [x] Tests: decode an idiom without `ipa`/`pos`; a word without `ipa` still returns `nil`; snapshots for an idiom card in each widget size.
5. [x] Build and run the app; screenshot an idiom card with the Vietnamese setting. (The app was built, not launched; the on-device screenshot moved to the live acceptance phase, and offscreen renders are in `plans/reports/cook-app-vocab-item-kinds-renders/`.)

## Verification

- `swift test` in `apps/macos/OSWidgetKit`; app builds; screenshots in `reports/acceptance.md` (phase 6).
