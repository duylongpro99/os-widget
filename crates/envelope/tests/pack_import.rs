//! The pack import fixtures against the published JSON Schema and the envelope's
//! `check_vocab`. The database import reuses the same fixtures, so a fixture that
//! one side accepts and the other rejects shows up here or in its tests.
//!
//! Every invalid fixture names the field it breaks in `_expect`, written like the
//! server's errors: `items[0].translation.meanings[0].examples`. A rule is caught
//! by the schema unless it is listed below.

use std::fs;
use std::path::{Path, PathBuf};

use envelope::parse_vocab;
use jsonschema::error::ValidationErrorKind;
use jsonschema::paths::LocationSegment;
use serde_json::{Map, Value, json};

/// Rules the schema cannot express that `check_vocab` enforces on every item.
const CHECKED_BY_ENVELOPE: &[&str] = &["translated-examples-count", "translated-meanings-count"];

/// Item rules the schema catches that `check_vocab` holds too, so a card posted
/// to `POST /items` obeys the same rule as an imported item. The other item rules
/// are file-only: `kind` may be left out of a body (it then means `word`), and the
/// envelope sets no length cap on `word`, no non-blank rule on synonyms or
/// examples, and ignores unknown keys.
const ALSO_CHECKED_BY_ENVELOPE: &[&str] = &[
    "audio-url-not-https",
    "definition-blank",
    "gloss-blank",
    "gloss-multi-line",
    "ipa-blank",
    "kind-unknown",
    "meanings-empty",
    "text-blank",
    "text-multi-line",
    "translated-definition-blank",
    "word-with-null-pos",
    "word-without-ipa",
];

/// Rules that need the pack or the whole file: only the server checks them.
const CHECKED_BY_SERVER_ONLY: &[&str] = &[
    "pack-unknown",
    "source-lang-mismatch",
    "target-lang-not-in-pack",
    "text-duplicate",
];

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/pack-import")
}

fn read(path: &Path) -> Value {
    let text = fs::read_to_string(path).unwrap_or_else(|e| panic!("{}: {e}", path.display()));
    serde_json::from_str(&text).unwrap_or_else(|e| panic!("{}: {e}", path.display()))
}

/// The fixtures of one folder by file stem, sorted so failures read in order.
fn fixtures(folder: &str) -> Vec<(String, Value)> {
    let mut out: Vec<(String, Value)> = fs::read_dir(root().join(folder))
        .unwrap()
        .map(|entry| entry.unwrap().path())
        .filter(|path| path.extension().is_some_and(|ext| ext == "json"))
        .map(|path| {
            let stem = path.file_stem().unwrap().to_string_lossy().into_owned();
            (stem, read(&path))
        })
        .collect();
    out.sort_by(|a, b| a.0.cmp(&b.0));
    out
}

fn validator() -> jsonschema::Validator {
    let schema = read(
        &Path::new(env!("CARGO_MANIFEST_DIR")).join("../../docs/schemas/pack-import.schema.json"),
    );
    jsonschema::draft202012::new(&schema).expect("the schema compiles")
}

/// Every schema error of `file`, as server-style field paths. A missing or an
/// unknown key is named by the key itself rather than by its parent.
fn schema_errors(validator: &jsonschema::Validator, file: &Value) -> Vec<String> {
    validator
        .iter_errors(file)
        .flat_map(|error| {
            let mut path = String::new();
            for segment in error.instance_path().iter() {
                match segment {
                    LocationSegment::Property(key) => push_key(&mut path, &key),
                    LocationSegment::Index(i) => path.push_str(&format!("[{i}]")),
                }
            }
            match error.kind() {
                ValidationErrorKind::Required { property } => {
                    let mut p = path.clone();
                    push_key(&mut p, property.as_str().unwrap());
                    vec![p]
                }
                ValidationErrorKind::AdditionalProperties { unexpected } => unexpected
                    .iter()
                    .map(|key| {
                        let mut p = path.clone();
                        push_key(&mut p, key);
                        p
                    })
                    .collect(),
                _ => vec![path],
            }
        })
        .collect()
}

fn push_key(path: &mut String, key: &str) {
    if !path.is_empty() {
        path.push('.');
    }
    path.push_str(key);
}

/// `item` of `file` as the vocab body the server stores and sends, with
/// its translation keyed by the file's `target_lang`.
fn as_vocab_body(file: &Value, item: &Value) -> Value {
    let mut body: Map<String, Value> = item.as_object().unwrap().clone();
    let text = body.remove("text").unwrap();
    let translation = body.remove("translation").unwrap();
    body.insert("word".into(), text);
    let lang = file["target_lang"].as_str().unwrap();
    body.insert("translations".into(), json!({ lang: translation }));
    Value::Object(body)
}

/// The first `check_vocab` error over the items of `file`, named like the file's fields.
fn envelope_error(file: &Value) -> Option<String> {
    let lang = file["target_lang"].as_str().unwrap();
    let items = file["items"].as_array().unwrap();
    items.iter().enumerate().find_map(|(i, item)| {
        let e = parse_vocab(&as_vocab_body(file, item)).err()?;
        let field = e
            .field
            .replacen(&format!("translations.{lang}"), "translation", 1)
            .replacen("word", "text", 1);
        Some(format!("items[{i}].{field}"))
    })
}

#[test]
fn valid_fixtures_pass_the_schema_and_check_vocab() {
    let validator = validator();
    let valid = fixtures("valid");
    assert!(
        valid.len() >= 4,
        "expected the word, idiom, collocation and phrase fixtures"
    );
    for (name, file) in &valid {
        assert_eq!(
            schema_errors(&validator, file),
            Vec::<String>::new(),
            "{name}"
        );
        assert_eq!(envelope_error(file), None, "{name}");
    }
}

#[test]
fn valid_fixtures_cover_every_kind() {
    let mut kinds: Vec<String> = fixtures("valid")
        .iter()
        .flat_map(|(_, file)| file["items"].as_array().unwrap().clone())
        .map(|item| item["kind"].as_str().unwrap().to_owned())
        .collect();
    kinds.sort();
    kinds.dedup();
    assert_eq!(kinds, ["collocation", "idiom", "phrase", "word"]);
}

#[test]
fn each_invalid_fixture_fails_on_its_expected_field() {
    let validator = validator();
    let invalid = fixtures("invalid");
    assert!(!invalid.is_empty());
    for (name, mut file) in invalid {
        let expect = file
            .as_object_mut()
            .unwrap()
            .remove("_expect")
            .unwrap_or_else(|| panic!("{name}: no _expect"));
        let expect = expect.as_str().unwrap();
        let schema = schema_errors(&validator, &file);

        if CHECKED_BY_ENVELOPE.contains(&name.as_str()) {
            assert_eq!(
                schema,
                Vec::<String>::new(),
                "{name}: the schema should not catch it"
            );
            assert_eq!(envelope_error(&file).as_deref(), Some(expect), "{name}");
        } else if CHECKED_BY_SERVER_ONLY.contains(&name.as_str()) {
            // Breaks nothing else, so the server's error is the only one.
            assert_eq!(
                schema,
                Vec::<String>::new(),
                "{name}: the schema should not catch it"
            );
            assert_eq!(envelope_error(&file), None, "{name}");
        } else {
            assert!(!schema.is_empty(), "{name}: the schema accepted it");
            assert!(
                schema.iter().all(|path| path == expect),
                "{name}: expected only {expect}, got {schema:?}"
            );
            if ALSO_CHECKED_BY_ENVELOPE.contains(&name.as_str()) {
                assert_eq!(
                    envelope_error(&file).as_deref(),
                    Some(expect),
                    "{name}: check_vocab should reject it on the same field"
                );
            }
        }
    }
}

#[test]
fn readme_lists_every_fixture() {
    let readme = fs::read_to_string(root().join("README.md")).unwrap();
    for folder in ["valid", "invalid"] {
        for (name, _) in fixtures(folder) {
            let file = format!("`{folder}/{name}.json`");
            assert!(readme.contains(&file), "README.md does not list {file}");
        }
    }
}

#[test]
fn rule_lists_name_existing_fixtures() {
    let names: Vec<String> = fixtures("invalid")
        .into_iter()
        .map(|(name, _)| name)
        .collect();
    for name in CHECKED_BY_ENVELOPE
        .iter()
        .chain(ALSO_CHECKED_BY_ENVELOPE)
        .chain(CHECKED_BY_SERVER_ONLY)
    {
        assert!(names.iter().any(|n| n == name), "no invalid fixture {name}");
    }
}
