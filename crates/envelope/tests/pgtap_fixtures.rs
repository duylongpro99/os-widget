//! The database import tests run the same fixtures as `pack_import.rs`: every
//! file under `tests/fixtures/pack-import/{valid,invalid}` must have its case in
//! `supabase/tests/pack_import_fixtures.test.sql`, which
//! `scripts/pack-import-pgtap.sh` generates, and each case must embed the
//! fixture as it is now. A fixture added, removed or edited without
//! regenerating that file fails here.

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use serde_json::Value;

/// The generator puts each embedded file between two of these tags.
const TAG: &str = "$fixture$";

/// What a case is made of: the file's JSON without its `_expect` key, and that
/// key (the one path an invalid fixture must be rejected at).
type Case = (Value, Option<String>);

/// Every fixture, keyed by `valid/<name>.json` or `invalid/<name>.json`.
fn fixtures() -> BTreeMap<String, Case> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/pack-import");
    let mut fixtures = BTreeMap::new();
    for folder in ["valid", "invalid"] {
        for entry in fs::read_dir(root.join(folder)).expect("fixture folder") {
            let path = entry.expect("fixture entry").path();
            let name = path.file_name().unwrap().to_str().expect("UTF-8 file name");
            if !name.ends_with(".json") {
                continue;
            }
            let text = fs::read_to_string(&path).expect("fixture file");
            let mut value: Value = serde_json::from_str(&text).expect("fixture JSON");
            let expect = value
                .as_object_mut()
                .and_then(|object| object.remove("_expect"))
                .and_then(|expect| expect.as_str().map(str::to_owned));
            fixtures.insert(format!("{folder}/{name}"), (value, expect));
        }
    }
    fixtures
}

/// Every case of the generated file, keyed by the fixture name of its
/// `-- fixture:` line: the JSON embedded after that line, and the path an
/// invalid case expects (`'{"<path>"}'::text[]`).
fn pgtap_cases() -> BTreeMap<String, Case> {
    let path = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../supabase/tests/pack_import_fixtures.test.sql");
    let text = fs::read_to_string(path).expect("generated pgTAP file");
    let mut cases = BTreeMap::new();
    for case in text.split("\n-- fixture: ").skip(1) {
        let (name, rest) = case.split_once('\n').expect("a case after its name");
        let (embedded, after) = rest
            .split_once(TAG)
            .and_then(|(_, after)| after.split_once(TAG))
            .unwrap_or_else(|| panic!("case {name} embeds no fixture"));
        let value = serde_json::from_str(embedded)
            .unwrap_or_else(|e| panic!("case {name} embeds invalid JSON: {e}"));
        let expect = after
            .split_once("'{\"")
            .and_then(|(_, path)| path.split_once("\"}'::text[]"))
            .map(|(path, _)| path.to_owned());
        cases.insert(name.to_owned(), (value, expect));
    }
    cases
}

#[test]
fn every_fixture_has_an_up_to_date_pgtap_case() {
    let fixtures = fixtures();
    assert!(!fixtures.is_empty(), "no fixture found");
    let cases = pgtap_cases();
    let missing: Vec<_> = fixtures.keys().filter(|k| !cases.contains_key(*k)).collect();
    let removed: Vec<_> = cases.keys().filter(|k| !fixtures.contains_key(*k)).collect();
    let changed: Vec<_> = fixtures
        .iter()
        .filter(|(k, v)| cases.get(*k).is_some_and(|case| case != *v))
        .map(|(k, _)| k)
        .collect();
    assert!(
        missing.is_empty() && removed.is_empty() && changed.is_empty(),
        "supabase/tests/pack_import_fixtures.test.sql is out of date \
         (missing {missing:?}, removed {removed:?}, changed {changed:?}): \
         run scripts/pack-import-pgtap.sh"
    );
}
