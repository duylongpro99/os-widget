---
phase: 6
title: "macOS translations and known words"
status: pending
priority: P1
effort: "6h"
dependencies: [5]
---

# Phase 6: macOS translations and known words

## Goal

Vocab cards in the popup, list, detail window and widget show the translation chosen by the user's
`translation_lang` (gloss plus translated definitions and examples, with the original word, IPA and POS), fall
back to the source meanings, re-render when the setting changes, and offer "Đã thuộc" in the popup and detail.

## Context

- `VocabContent.init?(json:)`: `OSWidgetKit/Sources/OSWidgetKit/Model/VocabContent.swift:52-73`; no
  `translations` today.
- Body shape (schema plan, envelope `crates/envelope/src/vocab.rs`): `translations: {"vi": {"gloss": "…",
  "meanings": [{"definition": "…", "examples": ["…"]}], "provider": "google"}}`, same meaning count as the
  source; `provider` optional. Per the schema plan's contract, stored entries never carry caller-supplied
  `translations` (stripped on write), so translations only come from `pack_word_body`. <!-- Updated: Red Team 2026-12-02 - schema contract: provider, stripped translations -->
- Render sites: `Cards/VocabCardView.swift`, `Cards/Compact/CompactVocabView.swift`,
  `Cards/ItemDetailContent.swift`, `apps/macos/Widget/VocabWidgetView.swift:51-71`,
  `apps/macos/App/MenuBar/ExpandedItemCard.swift:96-106`, `apps/macos/App/Detail/DetailWindowView.swift:221-230`.
- Queue: `Store/PendingAction.swift:5-10` (`read`, `delete`), outcomes `:27-41`; sent by `SyncEngine`.
- `account.translationLang` stored by phase 5 in `store.json`.

## Files

- Modify: `Model/VocabContent.swift` (`translations: [String: Translation]` with optional `provider`, lenient
  decode: a translation whose meaning count differs from the source is dropped)
- Create: `Model/VocabDisplay.swift` (`VocabDisplay.resolve(content:, setting:, preferredLanguages:)` →
  `{gloss?, meanings, lang?}`)
- Modify: the six render sites above to render a `VocabDisplay` (gloss under the word, translated meanings)
- Modify: `Widget/WidgetSnapshot.swift` (carry the resolved language setting so the widget resolves the same
  way) and the app-side snapshot builder
- Modify: `Store/PendingAction.swift` (`case known`), `Store/ItemStore.swift` (`markKnown(itemID)`: enqueue and
  hide nothing; the card shows "Đã thuộc ✓"), `Sync/APIClient.swift` (`markKnown`), `Sync/SyncEngine.swift`
  (send `.known` → `POST /items/{id}/known`)
- Modify: `apps/macos/App/MenuBar/ExpandedItemCard.swift`, `apps/macos/App/Detail/DetailWindowView.swift`,
  `apps/macos/App/Popup/PopupContentView.swift` (button "Đã thuộc" on vocab cards)
- Tests: `VocabTests.swift` (decode), new `VocabDisplayTests.swift`, `QueueTests.swift` (`.known` outcomes),
  `WidgetSnapshotTests.swift`

## Rules

- `setting == "system"`: language code of `preferredLanguages.first` (`Locale(identifier:).language
  .languageCode`); use it if `translations` has it, else source.
- Specific code: use it if present, else source.
- Never translate `word`, `ipa`, `pos`, `context`, synonyms or antonyms.
- When a translation is shown and has `provider`, a small caption "Dịch bởi <Provider>" (e.g. "Dịch bởi
  Google") appears under the meanings; no caption without `provider` or when the source is shown.
- `.known` outcomes: 2xx = done; 404 = removed from the queue **and** the card shows an error ("Không đánh
  dấu được từ này") instead of the done state; 401/403 stop; others as `read`. <!-- Updated: Red Team 2026-12-02 - 404 shows an error -->

## Tasks & Steps

1. [ ] Decode `translations`; tests: absent, valid `vi`, with and without `provider`, wrong meaning count
   (dropped), blank gloss (dropped), unknown keys ignored; caption text for a provider.
2. [ ] `VocabDisplay.resolve` and tests covering acceptance 8: `vi` setting → Vietnamese gloss and meanings
   with the original word; `system` with `["vi-VN", "en-US"]` → `vi`; `system` with `["ja-JP"]` and no `ja`
   → source; specific `fr` missing → source; changing the setting on the same `Item` changes the output
   (no resend).
3a. [ ] When the chosen translation has `provider == "google"`, every render site that shows it (popup card,
   detail, widget) shows the line "Dịch bởi Google" under the translated text (Google terms require it); other
   providers show nothing. Test in `VocabDisplay` tests. <!-- Updated: cross-plan review 2026-12-02 - provider attribution -->
3. [ ] Render sites use `VocabDisplay`; widget snapshot test shows the widget picks the same translation.
4. [ ] "Đã thuộc" button: enqueues `.known`, marks the item read (same as the existing read action) and shows
   a pending state, then the done state on 2xx or the error on 404; button hidden for non-vocab items and for
   local reminder items. Pre-migration vocab cards work because phase 2 backfills their `vocab_word`.
5. [ ] Queue tests for `.known` encode/decode and outcomes (404 → removed and flagged as error); `APIClientTests` for the request path and method.

## Verification

- `cd apps/macos/OSWidgetKit && swift test`
- `xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget build`
- One smoke card: a vocab item with a `vi` translation published through `POST /items` on the local stack
  (publish path, not the pack store): popup shows Vietnamese with the caption; switching the web setting to a
  missing language shows English without a new item. The full UI matrix with real pack translations is the
  pipeline plan's phase 8. <!-- Updated: Red Team 2026-12-02 - AC8 scope: unit tests plus one smoke card -->
  If the publish path also strips `translations`, insert the smoke item for the owner with SQL on the local
  stack instead.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Widget shows a different language than the app | snapshot test or visual mismatch | Resolution happens in one function fed the same stored setting. |
| Long Vietnamese text overflows widget sizes | clipped text | Same line limits as the source definition; verified in the visual check. |
| `.known` from an older queue entry | decode failure | `LossyArray` drops unknown entries (existing behaviour). |

## Rollback

Revert the app build; server data unaffected (known marks stay valid).
