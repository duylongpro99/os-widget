---
phase: 6
title: "macOS translations and known words"
status: completed
priority: P1
effort: "6h"
dependencies: [5]
---

# Phase 6: macOS translations and known words

## Goal

Vocab cards in the popup, list, detail window and widget show the translation chosen in the app's Settings
("Theo máy" or a language; stored locally, not on the server), with the original word, IPA and POS, fall back to
the source meanings, re-render when the setting changes, and offer "Đã thuộc" in the popup and detail.

## Context

- `VocabContent.init?(json:)`: `OSWidgetKit/Sources/OSWidgetKit/Model/VocabContent.swift:52-73`; no
  `translations` today.
- Body shape (schema plan, envelope `crates/envelope/src/vocab.rs`): `translations: {"vi": {"gloss": "…",
  "meanings": [{"definition": "…", "examples": ["…"]}], "provider": "google"}}`, same meaning count as the
  source. Packs are imported pre-translated, so `provider` is always null and no attribution line is shown.
  Stored entries never carry caller-supplied `translations`, so translations only come from `pack_word_body`.
- Render sites: `Cards/VocabCardView.swift`, `Cards/Compact/CompactVocabView.swift`,
  `Cards/ItemDetailContent.swift`, `apps/macos/Widget/VocabWidgetView.swift:51-71`,
  `apps/macos/App/MenuBar/ExpandedItemCard.swift:96-106`, `apps/macos/App/Detail/DetailWindowView.swift:221-230`.
- Queue: `Store/PendingAction.swift:5-10` (`read`, `delete`), outcomes `:27-41`; sent by `SyncEngine`.
- Settings: `apps/macos/App/Settings/SettingsWindow.swift`; local preferences in `Config/AppConfig.swift`
  (App Group `UserDefaults`, readable by the widget).

## Files

- Modify: `Model/VocabContent.swift` (`translations: [String: Translation]`, lenient decode: a translation whose
  meaning count differs from the source is dropped; unknown keys such as `provider` ignored)
- Modify: `Config/AppConfig.swift` (`translationLang`, default `system`) and
  `apps/macos/App/Settings/SettingsWindow.swift` (picker "Ngôn ngữ dịch": "Theo máy" plus every language code
  found in stored vocab items, labelled with `Locale.current.localizedString(forLanguageCode:)`; a change reloads
  widgets)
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

## Rules

- `setting == "system"`: language code of `preferredLanguages.first` (`Locale(identifier:).language
  .languageCode`); use it if `translations` has it, else source.
- Specific code: use it if present, else source.
- Never translate `word`, `ipa`, `pos`, `context`, synonyms or antonyms.
- `.known` outcomes: 2xx = done; 404 = removed from the queue **and** the card shows an error ("Không đánh
  dấu được từ này") instead of the done state; 401/403 stop; others as `read`.

## Tasks & Steps

1. [x] Decode `translations` leniently (absent, wrong meaning count or blank gloss dropped, unknown keys ignored).
2. [x] `VocabDisplay.resolve` per the rules; the same `Item` re-renders when the setting changes (no resend).
3. [x] "Ngôn ngữ dịch" picker in Settings; widget snapshot carries the setting so the widget resolves the same way.
4. [x] Render sites use `VocabDisplay`.
5. [x] "Đã thuộc" button: enqueues `.known`, marks the item read (same as the existing read action), shows a
   pending state, then the done state on 2xx or the error on 404; hidden for non-vocab and local reminder items.
   Pre-migration vocab cards work because phase 2 backfills their `vocab_word`.
6. [x] Build gate: `xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget build`.
   Existing Swift tests the change breaks are listed in `reports/phase-06.md`, not fixed.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| Widget shows a different language than the app | visual mismatch | Resolution happens in one function fed the same stored setting. |
| Long Vietnamese text overflows widget sizes | clipped text | Same line limits as the source definition; checked by the owner. |
| `.known` from an older queue entry | decode failure | `LossyArray` drops unknown entries (existing behaviour). |

## Rollback

Revert the app build; server data unaffected (known marks stay valid).
