# Phase 6 report: macOS translations and known words

Date: 2026-12-13. Status: done. Nothing was committed or installed, and the local defaults on this Mac were
not touched.

## What was built

- **`Model/VocabContent.swift`.** `translations` is now decoded leniently. A translation is kept only when:
  - it has a non-blank `gloss`;
  - its `meanings` array has exactly as many entries as the decoded source meanings;
  - every one of those entries has a non-blank `definition`.

  Any translation that fails one of these checks is dropped. Unknown keys such as `provider` are ignored.
  `Translation` is now `{gloss, meanings}`. The previous in-place localisation was removed: `language`,
  `translationProvider`, `gloss`, `localized(to:)`, `tag` and `pronunciationLine(withTag:)` are gone from
  `VocabContent`.
- **`Model/VocabDisplay.swift` (new).** `VocabDisplay.resolve(content:setting:preferredLanguages:)` returns
  `content` (the item as sent), `gloss?`, `meanings` and `lang?`. It resolves as follows:
  - `"system"`, or a blank value: the language code of `preferredLanguages.first`, read with
    `Locale(identifier:).language.languageCode`.
  - A specific code: that code.
  - In both cases the translation is used when the item has one in that language. Otherwise the source
    meanings are shown and `lang` is `nil`.

  The word, IPA, POS, context, synonyms and antonyms are always read from `content`, so they are never
  translated. `labels`, `tag` and `pronunciationLine(withTag:)` now live on `VocabDisplay`. The labels are
  Vietnamese when `lang == "vi"` and English otherwise.
- **`Model/VocabLanguage.swift`.** The old `en`/`vi` enum was removed, along with its own defaults key
  (`vocab_language`) and the Google attribution. The file now holds only `VocabLabels`
  (`.english`, `.vietnamese`, `forLanguage(_:)`). No attribution line is shown anywhere.
- **`Config/AppConfig.swift`.**
  - New `translationLangKey = "translation_lang"`.
  - New `sharedDefaults`, the App Group `UserDefaults` that the widget can read. It moved here from the old
    `VocabLanguage.defaults`.
  - New read-only `translationLang`, which defaults to `system`.
  - The views and the Settings picker read and write the value through `@AppStorage` on that key. A change
    therefore redraws every open card with the same `Item`, and nothing is sent again.
- **Settings, "Từ vựng" tab.** The "Ngôn ngữ dịch" picker offers:
  - "Theo máy";
  - every language code found in the stored vocab items' `translations`, plus the current choice so the
    picker can always show it.

  Each code is labelled with `Locale.current.localizedString(forLanguageCode:)` and falls back to the code
  itself. A change calls `WidgetCenter.shared.reloadAllTimelines()`. `VocabSettingsView` now receives the
  store.
- **Widget.**
  - `WidgetSnapshot` has a new `translationLang: String?`. It is synthesized-optional, so an older encoding
    still decodes, and `nil` means `system`.
  - `display(_:)` resolves through `VocabDisplay` with that value.
  - `WidgetSnapshot.make` and `WidgetTimeline.entries` take `translationLang`.
  - `ItemsProvider`, in the widget, and `WidgetReloader`, the app-side snapshot builder, both pass
    `AppConfig().translationLang`. The two processes therefore resolve the same stored value in the same
    function.
- **Render sites.** All six now use `VocabDisplay`:
  - `VocabCardView`: the gloss sits under the header, followed by the translated meanings and labels.
  - `CompactVocabView`: the gloss takes one line of the budget before the definition.
  - `ItemDetailContent`: translated meanings and labels. A translated item hides the summary, which is the
    English first meaning, because the gloss is already shown under the word in the band.
  - `ExpandedItemCard` and `DetailWindowView`: the gloss sits under the word in the band.
    `VocabPronunciation` now takes a `VocabDisplay`.
  - `VocabWidgetView`: the gloss sits under the word, on one line.
- **Known words.**
  - `PendingAction.Operation.known` is new. The new instance method `action.outcome(for:)` maps a 404 for
    `.known` to `.rejected`, so the action leaves the queue and is marked failed. Every other status uses the
    existing table: 2xx means done, 401 and 403 stop, 408, 429 and 5xx retry, and other 4xx are rejected.
  - `APIClient.markKnown(id:)` sends `POST /items/{id}/known`. `SyncEngine.sendQueue` sends `.known` actions
    through it.
  - `ItemStore.markKnown(_:)` works only for a synced, undeleted vocab item. It enqueues `.read(true)` when the
    item is unread, and then `.known`. It hides nothing.
  - A `.known` action is never replaced by a later read, unread or delete, and a second press does not
    queue it twice.
  - `knownState(of:)` reports `.pending` while the action is queued. After that it reports `.done` or
    `.failed`, recorded in `complete(_:outcome:)`. `clearAccount()` clears these results.
  - `KnownState.label` gives "Đang đánh dấu…", "Đã thuộc ✓" or "Không đánh dấu được từ này".
  - `Item.canBeMarkedKnown` is true only for a vocab item that is not local.
- **"Đã thuộc" buttons.**
  - `ExpandedItemCard` and `DetailPane` show an "Đã thuộc" pill in the footer. Once it is pressed, the pill
    is replaced by the state label, shown in red for the error.
  - The popup's `PopupContentView` shows a small "Đã thuộc" button under the card, only when
    `onMarkKnown` is set.
  - The button is hidden for items that are not vocab items and for local reminder rows.

## Deviations and reasons

1. **`App/Popup/PopupController.swift` was edited, although the phase Files list does not include it.**
   The popup's content gets its actions only as closures from the controller. Passing the "Đã thuộc"
   closure there was the only way to wire the button. The controller also builds that closure only for
   items where `canBeMarkedKnown` is true.
2. **`Widget/WidgetTimeline.swift` and `Widget/ItemsProvider.swift` were edited.** The widget builds its own
   snapshots through `WidgetTimeline.entries`, not the app's builder. The setting has to pass through
   those two files to reach the widget's snapshot.
3. **The setting lives in the App Group defaults, not in `AppConfig`'s own `.standard` defaults.** The widget
   can read only the App Group defaults. `AppConfig` exposes the setting as `translationLang` and adds the
   `shared` defaults. The old key `vocab_language`, whose default was `vi`, is no longer read, and there is
   no migration. Every Mac starts on "Theo máy", as the phase specifies.
4. **The popup closes after "Đã thuộc".** The button marks the item read, like clicking the card, and the
   popup already closes for a read item. For that reason the pending, done and error states are visible
   only in the list and the detail window.
5. **The known results are not persisted.** A queued mark survives a restart and still shows as pending,
   because the queue is persisted. A finished "Đã thuộc ✓" or error resets after a relaunch, so the button
   shows again. Pressing it again is harmless: the route returns 204 again for an item that is already
   known. Persisting the results would have meant changing `StoreFile`, which is outside the phase.
6. **The widget reload is still triggered by Settings,** as before. The app-side snapshot also carries the
   setting. After a change, the next item change can cost at most one extra reload, which the reload policy
   counts.

## Build evidence

- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget build`
  ends with `** BUILD SUCCEEDED **`. Grepping the output for `error:` and `warning:` finds nothing.
- `xcodebuild -project OSWidget.xcodeproj -scheme OSWidgetWidget build` also ends with `** BUILD SUCCEEDED **`
  and no warnings.
- A scratch-only check was run outside the repo and was not added to the tests. It decoded `vi`, `fr`
  (wrong meaning count), `de` (blank gloss) and `es` (a blank translated definition): only `vi` was kept.
  Its other results:
  - `system` with `vi-VN` gives `vi` and the Vietnamese labels.
  - `system` with `en-US` gives the source.
  - `fr` with no `fr` translation gives the source.
  - The queue after `markKnown` was `[read(true), known]`, then `[known, read(false)]` after `markUnread`.
  - Outcomes: 404 → rejected, then the state is `.failed`; 204 → done; 401 → stop; 500 → retry.
  - A `.known` action survives a Codable round trip.

## Existing Swift tests that break (`swift test` in `apps/macos/OSWidgetKit`, not fixed)

The test target already failed to compile after phase 5, because of `RealtimeSignalTests.swift`. As in
phase 5, the remaining tests were run in a scratch copy outside the repo.

These test files no longer compile because of this phase:

- **`VocabItemKindTests.swift` (17 tests).** It uses `VocabLanguage`, `VocabContent.localized(to:)`, `.tag`,
  `.pronunciationLine(withTag:)` and `ItemDetailContent.summary(of:language:)`, which now takes
  `translationLang:`.
- **`VocabTests.swift` (17 tests).** It uses `VocabLanguage` and `localized(to:)`. Four of its tests are about
  translations:
  - `aTranslationReplacesTheMeaningsAndTheLabelsFollowIt`
  - `englishKeepsTheSourceMeaningsAndEnglishLabels`
  - `withoutATranslationTheItemStaysInEnglishThroughout`
  - `aTranslationWithoutGlossOrMeaningsIsIgnored`

  The others in the file are decoding and pronunciation tests, which break only because the file no longer
  compiles.
- **`CompactCardTests.swift` (15 tests).** `CompactVocabView.layout(for:lines:)` now takes a `VocabDisplay`
  instead of a `VocabContent`.

With those three files and `RealtimeSignalTests.swift` removed, 455 tests in 42 suites ran. Every failure is
in `SyncEngineTests.swift`:

- The same 15 tests that phase 5 listed (its fake server does not expect `GET /me`).
- `aScheduledRetryRunsARound`, which phase 5 did not list. It waits until exactly one request was made and
  then expects only `GET /events`. The round now also sends phase 5's `GET /me`, so the test fails
  consistently (3 of 3 runs). This phase's change does not touch the round shape; it only adds a `.known`
  case to the queue.

All other suites pass, including `QueueTests`, `WidgetSnapshotTests`, `WidgetReloadPolicyTests`,
`ConfigTests`, `StoreApplyTests` and `CardsTests`.

## Unresolved questions

- Should "Đã thuộc ✓" survive a relaunch (deviation 5)? That would need a persisted field in `StoreFile`.
- The old `vocab_language` default was `vi`. On a Mac whose first preferred language is not Vietnamese,
  "Theo máy" now shows the source meanings until the owner picks "Tiếng Việt".
