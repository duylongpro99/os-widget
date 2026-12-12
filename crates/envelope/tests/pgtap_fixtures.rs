//! The database import tests run the same fixtures as `pack_import.rs`: every
//! file under `tests/fixtures/pack-import/{valid,invalid}` must have its case in
//! `supabase/tests/pack_import_fixtures.test.sql`, which
//! `scripts/pack-import-pgtap.sh` generates. A fixture added without
//! regenerating that file fails here.

use std::collections::BTreeSet;
use std::fs;
use std::path::Path;

fn fixture_names() -> BTreeSet<String> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/pack-import");
    let mut names = BTreeSet::new();
    for folder in ["valid", "invalid"] {
        for entry in fs::read_dir(root.join(folder)).expect("fixture folder") {
            let name = entry.expect("fixture entry").file_name();
            let name = name.to_str().expect("UTF-8 file name");
            if name.ends_with(".json") {
                names.insert(format!("{folder}/{name}"));
            }
        }
    }
    names
}

fn pgtap_cases() -> BTreeSet<String> {
    let path = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../supabase/tests/pack_import_fixtures.test.sql");
    fs::read_to_string(path)
        .expect("generated pgTAP file")
        .lines()
        .filter_map(|line| line.strip_prefix("-- fixture: "))
        .map(str::to_owned)
        .collect()
}

#[test]
fn every_fixture_has_a_pgtap_case() {
    let fixtures = fixture_names();
    assert!(!fixtures.is_empty(), "no fixture found");
    let cases = pgtap_cases();
    let missing: Vec<_> = fixtures.difference(&cases).collect();
    let stale: Vec<_> = cases.difference(&fixtures).collect();
    assert!(
        missing.is_empty() && stale.is_empty(),
        "supabase/tests/pack_import_fixtures.test.sql is out of date \
         (missing {missing:?}, removed {stale:?}): run scripts/pack-import-pgtap.sh"
    );
}
