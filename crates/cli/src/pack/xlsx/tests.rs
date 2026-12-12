use std::path::PathBuf;

use rust_xlsxwriter::{Workbook, Worksheet};
use serde_json::{Value, json};

use super::*;

/// The shared import fixtures of the envelope crate.
pub fn fixtures_dir() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../envelope/tests/fixtures/pack-import")
}

/// The workbooks built from the valid fixtures, committed for manual runs.
fn xlsx_fixtures_dir() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/pack-import")
}

/// `(file name without .json, content)` of every fixture in `valid` or `invalid`.
pub fn fixtures(kind: &str) -> Vec<(String, Value)> {
    let mut out: Vec<(String, Value)> = std::fs::read_dir(fixtures_dir().join(kind))
        .unwrap()
        .map(|e| e.unwrap().path())
        .filter(|p| p.extension().is_some_and(|x| x == "json"))
        .map(|p| {
            let name = p.file_stem().unwrap().to_string_lossy().into_owned();
            let value = serde_json::from_slice(&std::fs::read(&p).unwrap()).unwrap();
            (name, value)
        })
        .collect();
    out.sort_by(|a, b| a.0.cmp(&b.0));
    assert!(!out.is_empty(), "no {kind} fixtures");
    out
}

/// The file as a workbook can hold it: no `$schema`, and a key that is `null`
/// or an empty list left out, which the format treats the same.
pub fn canonical(value: &Value) -> Value {
    match value {
        Value::Object(map) => Value::Object(
            map.iter()
                .filter(|(k, v)| {
                    *k != "$schema" && !v.is_null() && !matches!(v, Value::Array(a) if a.is_empty())
                })
                .map(|(k, v)| (k.clone(), canonical(v)))
                .collect(),
        ),
        Value::Array(list) => Value::Array(list.iter().map(canonical).collect()),
        other => other.clone(),
    }
}

fn round_trip(file: &Value) -> Converted {
    read(&write(file).unwrap()).unwrap()
}

#[test]
fn every_valid_fixture_round_trips_through_a_workbook() {
    for (name, file) in fixtures("valid") {
        assert_eq!(round_trip(&file).file, canonical(&file), "{name}");
    }
}

#[test]
fn committed_workbooks_match_the_json_fixtures() {
    for (name, file) in fixtures("valid") {
        let path = xlsx_fixtures_dir().join(format!("{name}.xlsx"));
        let bytes = std::fs::read(&path).unwrap_or_else(|e| {
            panic!(
                "{}: {e}; rebuild with `cargo test -p cli -- --ignored write_xlsx_fixtures`",
                path.display()
            )
        });
        assert_eq!(read(&bytes).unwrap().file, canonical(&file), "{name}");
    }
}

/// Rebuilds `crates/cli/tests/fixtures/pack-import/*.xlsx` from the JSON fixtures.
#[test]
#[ignore = "writes the committed workbooks; run on purpose after a fixture changes"]
fn write_xlsx_fixtures() {
    let dir = xlsx_fixtures_dir();
    std::fs::create_dir_all(&dir).unwrap();
    for (name, file) in fixtures("valid") {
        std::fs::write(dir.join(format!("{name}.xlsx")), write(&file).unwrap()).unwrap();
    }
}

#[test]
fn server_error_paths_of_the_invalid_fixtures_point_at_their_cell() {
    // Fixtures a workbook can hold, with the cell their expected error points at.
    // The others break a rule no sheet can express (an unknown key, a blank list
    // element, an empty list, a missing translation), hold blanks or outer spaces
    // that a cell loses when trimmed, or are refused by the reader itself.
    let expected = [
        ("audio-url-not-https", "items!R2 (audio_url)"),
        ("format-unknown", "pack!R1 (format)"),
        ("gloss-multi-line", "items!R2 (gloss)"),
        ("items-too-many", "items"),
        ("kind-missing", "items!R2 (kind)"),
        ("kind-unknown", "items!R2 (kind)"),
        ("origin-too-long", "pack!R5 (origin)"),
        ("pack-not-a-slug", "pack!R2 (pack)"),
        ("pack-unknown", "pack!R2 (pack)"),
        ("source-lang-mismatch", "pack!R3 (source_lang)"),
        ("source-lang-not-a-code", "pack!R3 (source_lang)"),
        ("target-lang-not-in-pack", "pack!R4 (target_lang)"),
        ("text-multi-line", "items!R2 (text)"),
        ("text-too-long", "items!R2 (text)"),
        (
            "translated-examples-count",
            "items!R2 (examples_translated)",
        ),
        ("word-with-null-pos", "items!R2 (pos)"),
        ("word-without-ipa", "items!R2 (ipa)"),
    ];
    let mut held = Vec::new();
    for (name, mut file) in fixtures("invalid") {
        let path = file
            .as_object_mut()
            .unwrap()
            .remove("_expect")
            .unwrap()
            .as_str()
            .unwrap()
            .to_owned();
        // A blank text cannot open an item: the reader reports that row itself.
        let Ok(converted) = read(&write(&file).unwrap()) else {
            continue;
        };
        if converted.file != canonical(&file) {
            continue;
        }
        held.push(name.clone());
        let want = expected
            .iter()
            .find(|(n, _)| *n == name)
            .map(|(_, cell)| *cell)
            .unwrap_or_else(|| panic!("{name}: a workbook holds it; add its cell to the table"));
        assert_eq!(converted.map.locate(&path), want, "{name} ({path})");
    }
    let names: Vec<&str> = expected.iter().map(|(n, _)| *n).collect();
    assert_eq!(held, names);
}

/// The four rows of section 3 of the format doc: a word with two meanings, an
/// idiom and a collocation.
fn doc_example() -> Converted {
    let file = json!({
        "format": "os-widget/pack-import@1", "pack": "english", "source_lang": "en",
        "target_lang": "vi", "origin": "o",
        "items": [
            { "text": "serendipity", "kind": "word", "ipa": "/x/", "pos": "noun",
              "meanings": [{ "definition": "a" }, { "definition": "b" }],
              "translation": { "gloss": "g", "meanings": [{ "definition": "a" }, { "definition": "b" }] } },
            { "text": "break the ice", "kind": "idiom",
              "meanings": [{ "definition": "c" }],
              "translation": { "gloss": "g", "meanings": [{ "definition": "c" }] } },
            { "text": "heavy rain", "kind": "collocation",
              "meanings": [{ "definition": "d", "examples": ["e1", "e2"] }],
              "translation": { "gloss": "g", "meanings": [{ "definition": "d", "examples": ["f1", "f2"] }] } }
        ]
    });
    round_trip(&file)
}

#[test]
fn json_paths_map_to_the_row_of_their_item_or_meaning() {
    let map = doc_example().map;
    for (path, cell) in [
        ("items[0]", "items!R2"),
        ("items[0].text", "items!R2 (text)"),
        ("items[0].synonyms[1]", "items!R2 (synonyms)"),
        ("items[0].meanings", "items!R2 (definition)"),
        ("items[0].meanings[1]", "items!R3"),
        ("items[0].meanings[1].definition", "items!R3 (definition)"),
        ("items[0].translation", "items!R2 (gloss)"),
        ("items[0].translation.gloss", "items!R2 (gloss)"),
        (
            "items[0].translation.meanings",
            "items!R2 (definition_translated)",
        ),
        (
            "items[0].translation.meanings[1].definition",
            "items!R3 (definition_translated)",
        ),
        ("items[1].kind", "items!R4 (kind)"),
        ("items[2].meanings[0].examples[1]", "items!R5 (examples)"),
        (
            "items[2].translation.meanings[0].examples",
            "items!R5 (examples_translated)",
        ),
        ("items[2].transaltion", "items!R5"),
        ("pack", "pack!R2 (pack)"),
        ("origin", "pack!R5 (origin)"),
        ("items", "items"),
        ("items[9].text", "items[9].text"),
        ("$schema", "$schema"),
    ] {
        assert_eq!(map.locate(path), cell, "{path}");
    }
}

// --- workbooks with layout problems ---

/// A workbook from `build`, given the `pack` sheet with a valid header unless
/// `with_pack` is false.
fn workbook(with_pack: bool, build: impl FnOnce(&mut Worksheet)) -> Vec<u8> {
    let mut book = Workbook::new();
    if with_pack {
        let pack = book.add_worksheet();
        pack.set_name("pack").unwrap();
        for (r, (k, v)) in [
            ("format", "os-widget/pack-import@1"),
            ("pack", "english"),
            ("source_lang", "en"),
            ("target_lang", "vi"),
            ("origin", "o"),
        ]
        .iter()
        .enumerate()
        {
            pack.write_string(r as u32, 0, *k).unwrap();
            pack.write_string(r as u32, 1, *v).unwrap();
        }
    }
    let items = book.add_worksheet();
    items.set_name("items").unwrap();
    build(items);
    book.save_to_buffer().unwrap()
}

fn header(sheet: &mut Worksheet) {
    for (c, name) in ITEM_COLUMNS.iter().enumerate() {
        sheet.write_string(0, c as u16, *name).unwrap();
    }
}

/// Writes `cells` (column name, value) on 0-based `row`.
fn row(sheet: &mut Worksheet, row: u32, cells: &[(&str, &str)]) {
    for (column, value) in cells {
        let c = ITEM_COLUMNS.iter().position(|n| n == column).unwrap();
        sheet.write_string(row, c as u16, *value).unwrap();
    }
}

fn idiom(sheet: &mut Worksheet, r: u32) {
    row(
        sheet,
        r,
        &[
            ("text", "break the ice"),
            ("kind", "idiom"),
            ("gloss", "phá vỡ sự ngại ngùng"),
            ("definition", "to make people relax"),
            ("definition_translated", "làm mọi người bớt ngại"),
        ],
    );
}

fn errors(bytes: &[u8]) -> Vec<String> {
    read(bytes)
        .unwrap_err()
        .iter()
        .map(ToString::to_string)
        .collect()
}

#[test]
fn a_missing_sheet_is_named() {
    let bytes = workbook(false, |s| {
        header(s);
        idiom(s, 1);
    });
    assert_eq!(
        errors(&bytes),
        ["pack: the workbook has no sheet named `pack`"]
    );
}

#[test]
fn a_wrong_header_is_reported_on_row_1() {
    let bytes = workbook(true, |s| {
        header(s);
        s.write_string(0, 8, "translation").unwrap();
        idiom(s, 1);
    });
    let errors = errors(&bytes);
    assert_eq!(errors.len(), 1, "{errors:?}");
    assert!(errors[0].starts_with("items!R1: the first row must be exactly these columns"));
}

#[test]
fn an_item_level_cell_on_a_continuation_row_is_reported() {
    let bytes = workbook(true, |s| {
        header(s);
        idiom(s, 1);
        row(
            s,
            2,
            &[("kind", "idiom"), ("gloss", "x"), ("definition", "more")],
        );
    });
    let errors = errors(&bytes);
    assert_eq!(errors.len(), 2, "{errors:?}");
    assert!(errors[0].starts_with("items!R3 (kind): must be empty on a row without text"));
    assert!(errors[1].starts_with("items!R3 (gloss): must be empty"));
}

#[test]
fn a_continuation_row_before_any_item_is_reported() {
    let bytes = workbook(true, |s| {
        header(s);
        row(s, 1, &[("definition", "orphan")]);
        idiom(s, 2);
    });
    let errors = errors(&bytes);
    assert_eq!(errors.len(), 1, "{errors:?}");
    assert!(errors[0].starts_with("items!R2 (text): is empty, but no item above"));
}

#[test]
fn a_number_or_date_cell_asks_for_text_format() {
    let bytes = workbook(true, |s| {
        header(s);
        idiom(s, 1);
        s.write_number(1, 3, 1984).unwrap();
        s.write_boolean(1, 5, true).unwrap();
    });
    let errors = errors(&bytes);
    assert_eq!(
        errors,
        [
            "items!R2 (pos): is a number, not text: format the column as Text, then type the value again",
            "items!R2 (context): is a TRUE/FALSE value, not text: format the column as Text, then type the value again",
        ]
    );
}

#[test]
fn a_date_cell_asks_for_text_format() {
    let date = rust_xlsxwriter::Format::new().set_num_format("yyyy-mm-dd");
    let bytes = workbook(true, |s| {
        header(s);
        idiom(s, 1);
        s.write_number_with_format(1, 5, 45000.0, &date).unwrap();
    });
    assert_eq!(
        errors(&bytes),
        [
            "items!R2 (context): is a date or time, not text: format the column as Text, then type the value again"
        ]
    );
}

#[test]
fn a_cell_right_of_the_header_is_reported() {
    let bytes = workbook(true, |s| {
        header(s);
        idiom(s, 1);
        s.write_string(1, 13, "stray").unwrap();
    });
    assert_eq!(
        errors(&bytes),
        ["items!R2 (N): is outside the 13 columns of the header"]
    );
}

#[test]
fn an_unknown_or_repeated_pack_key_is_reported() {
    let mut book = Workbook::new();
    let pack = book.add_worksheet();
    pack.set_name("pack").unwrap();
    pack.write_string(0, 0, "pack").unwrap();
    pack.write_string(0, 1, "english").unwrap();
    pack.write_string(1, 0, "slug").unwrap();
    pack.write_string(2, 0, "pack").unwrap();
    let items = book.add_worksheet();
    items.set_name("items").unwrap();
    header(items);
    idiom(items, 1);
    let errors = errors(&book.save_to_buffer().unwrap());
    assert_eq!(errors.len(), 2, "{errors:?}");
    assert!(errors[0].starts_with("pack!R2 (A): `slug` is not a key of the pack sheet"));
    assert_eq!(errors[1], "pack!R3 (A): `pack` is already given on row 1");
}

#[test]
fn bytes_that_are_not_a_workbook_are_reported() {
    let errors = errors(b"{\"format\": \"json\"}");
    assert_eq!(errors.len(), 1);
    assert!(errors[0].starts_with("file: is not a readable .xlsx workbook"));
}

#[test]
fn cells_are_trimmed_lists_split_by_line_and_blank_rows_skipped() {
    let bytes = workbook(true, |s| {
        header(s);
        row(
            s,
            1,
            &[
                ("text", "  give up "),
                ("kind", "phrase"),
                ("synonyms", "quit\r\n\r\n  abandon \rstop"),
                ("gloss", "từ bỏ"),
                ("definition", "to stop trying"),
                ("examples", "Don't give up.\n"),
                ("definition_translated", "thôi cố"),
                ("examples_translated", "Đừng bỏ cuộc."),
            ],
        );
        row(
            s,
            3,
            &[
                ("definition", "to surrender"),
                ("definition_translated", "đầu hàng"),
            ],
        );
    });
    let converted = read(&bytes).unwrap();
    assert_eq!(
        converted.file["items"],
        json!([{
            "text": "give up",
            "kind": "phrase",
            "synonyms": ["quit", "abandon", "stop"],
            "meanings": [
                { "definition": "to stop trying", "examples": ["Don't give up."] },
                { "definition": "to surrender" }
            ],
            "translation": {
                "gloss": "từ bỏ",
                "meanings": [
                    { "definition": "thôi cố", "examples": ["Đừng bỏ cuộc."] },
                    { "definition": "đầu hàng" }
                ]
            }
        }])
    );
    // Row 3 is blank, so the second meaning comes from row 4.
    assert_eq!(converted.map.locate("items[0].meanings[1]"), "items!R4");
}

#[test]
fn an_empty_pack_value_is_left_for_the_server_to_report() {
    let mut book = Workbook::new();
    let pack = book.add_worksheet();
    pack.set_name("pack").unwrap();
    pack.write_string(0, 0, "origin").unwrap();
    let items = book.add_worksheet();
    items.set_name("items").unwrap();
    header(items);
    idiom(items, 1);
    let converted = read(&book.save_to_buffer().unwrap()).unwrap();
    assert!(converted.file.get("origin").is_none());
    assert_eq!(converted.map.locate("origin"), "pack!R1 (origin)");
    assert_eq!(converted.map.locate("pack"), "pack (pack)");
}

#[test]
fn column_letters_go_past_z() {
    assert_eq!(column_letter(0), "A");
    assert_eq!(column_letter(13), "N");
    assert_eq!(column_letter(25), "Z");
    assert_eq!(column_letter(26), "AA");
    assert_eq!(column_letter(701), "ZZ");
    assert_eq!(column_letter(702), "AAA");
}
