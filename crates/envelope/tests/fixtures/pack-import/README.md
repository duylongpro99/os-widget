# Pack import fixtures

Shared examples of the pack import format (`docs/pack-import-format.md`,
`docs/schemas/pack-import.schema.json`). The envelope tests
(`crates/envelope/tests/pack_import.rs`) and the database import tests both run
every file here, so the two validators stay in step. Add a fixture here, never
only on one side.

All files import into the pack `english` (`source_lang` `en`, `target_langs`
`{vi}`), as created by the language pack migration.

## Valid

Each file must pass the schema, and every item, mapped to a vocab body with its
translation, must pass `envelope::check_vocab`.

| File | Content |
|---|---|
| `valid/word.json` | One word with every optional field, two meanings, and a `$schema` key |
| `valid/idiom.json` | An idiom with `ipa`, `pos` and `audio_url` set to `null` |
| `valid/collocation.json` | A collocation without `ipa`, `pos` or any optional key, two examples |
| `valid/phrase-with-pos.json` | A phrasal verb that gives `pos` but no `ipa` |
| `valid/long-text.json` | A phrase whose `text` is exactly 200 characters, the longest allowed |
| `valid/mixed.json` | A word, an idiom and a collocation in one file |

## Invalid

Each file breaks one rule. Its `"_expect"` key names the field the error must
point at, in the server's notation; strip the key before validating. The
"Caught by" column says which check rejects it: the schema, `check_vocab` (rules
across fields of one item), or only the server (rules that need the pack or the
whole file). Item rules that `check_vocab` holds as well (such as a word
without `ipa`) are also run through it, on the same field; the list is
`ALSO_CHECKED_BY_ENVELOPE` in `crates/envelope/tests/pack_import.rs`.

| File | `_expect` | Rule | Caught by |
|---|---|---|---|
| `invalid/format-unknown.json` | `format` | `format` is exactly `os-widget/pack-import@1` | schema |
| `invalid/pack-not-a-slug.json` | `pack` | `pack` is a pack slug | schema |
| `invalid/pack-unknown.json` | `pack` | the pack exists | server |
| `invalid/source-lang-not-a-code.json` | `source_lang` | a 2 or 3 letter lower-case code | schema |
| `invalid/source-lang-mismatch.json` | `source_lang` | equals the pack's `source_lang` | server |
| `invalid/target-lang-not-in-pack.json` | `target_lang` | one of the pack's `target_langs` | server |
| `invalid/origin-blank.json` | `origin` | `origin` is not blank | schema |
| `invalid/origin-too-long.json` | `origin` | `origin` has at most 200 characters | schema |
| `invalid/items-empty.json` | `items` | at least 1 item | schema |
| `invalid/items-too-many.json` | `items` | at most 2,000 items | schema |
| `invalid/top-level-unknown-key.json` | `packs` | no top-level key besides the known ones and `$schema` | schema |
| `invalid/text-blank.json` | `items[0].text` | `text` is not blank | schema |
| `invalid/text-multi-line.json` | `items[0].text` | `text` is one line | schema |
| `invalid/text-too-long.json` | `items[0].text` | `text` has at most 200 characters | schema |
| `invalid/text-duplicate.json` | `items[1].text` | `lower(btrim(text))` is unique in the file | server |
| `invalid/kind-unknown.json` | `items[0].kind` | `kind` is `word`, `phrase`, `idiom` or `collocation` | schema |
| `invalid/kind-missing.json` | `items[0].kind` | `kind` is required | schema |
| `invalid/word-without-ipa.json` | `items[0].ipa` | a word has `ipa` | schema |
| `invalid/word-with-null-pos.json` | `items[0].pos` | a word has a `pos` that is not `null` | schema |
| `invalid/ipa-blank.json` | `items[0].ipa` | `ipa`, when given, is not blank | schema |
| `invalid/audio-url-not-https.json` | `items[0].audio_url` | `audio_url` starts with `https://` | schema |
| `invalid/synonym-blank.json` | `items[0].synonyms[1]` | list elements are not blank | schema |
| `invalid/meanings-empty.json` | `items[0].meanings` | at least one meaning | schema |
| `invalid/definition-blank.json` | `items[0].meanings[0].definition` | `definition` is not blank | schema |
| `invalid/example-blank.json` | `items[0].meanings[0].examples[0]` | examples are not blank | schema |
| `invalid/translation-missing.json` | `items[0].translation` | `translation` is required | schema |
| `invalid/gloss-blank.json` | `items[0].translation.gloss` | `gloss` is not blank | schema |
| `invalid/gloss-multi-line.json` | `items[0].translation.gloss` | `gloss` is one line | schema |
| `invalid/translated-definition-blank.json` | `items[0].translation.meanings[0].definition` | a translated `definition` is not blank | schema |
| `invalid/translated-meanings-count.json` | `items[0].translation.meanings` | as many translated meanings as meanings | `check_vocab` |
| `invalid/translated-examples-count.json` | `items[0].translation.meanings[0].examples` | as many translated examples as in the source meaning | `check_vocab` |
| `invalid/item-unknown-key.json` | `items[0].transaltion` | no unknown key in an item | schema |
