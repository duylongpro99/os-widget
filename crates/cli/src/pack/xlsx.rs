//! Excel form of the pack import format (`docs/pack-import-format.md`, section 3).
//!
//! [`read`] turns a workbook into the import JSON and keeps, for every item and
//! meaning, the row it came from, so the errors the server returns for a JSON
//! path can be shown as a cell. It only checks the layout of the sheets, which
//! the server never sees: every rule about the values is the server's. [`write`]
//! does the reverse, for templates and tests.

use std::collections::HashMap;
use std::io::Cursor;

use calamine::{Data, Range, Reader, Xlsx, open_workbook_from_rs};
use rust_xlsxwriter::{Format, Workbook, Worksheet, XlsxError};
use serde_json::{Map, Value};

pub const PACK_SHEET: &str = "pack";
pub const ITEMS_SHEET: &str = "items";

/// Keys of the `pack` sheet, in the order the template writes them.
pub const PACK_KEYS: [&str; 5] = ["format", "pack", "source_lang", "target_lang", "origin"];

/// The header of the `items` sheet, in order.
pub const ITEM_COLUMNS: [&str; 13] = [
    "text",
    "kind",
    "ipa",
    "pos",
    "audio_url",
    "context",
    "synonyms",
    "antonyms",
    "gloss",
    "definition",
    "examples",
    "definition_translated",
    "examples_translated",
];

/// Item-level columns: filled on the row that opens an item, empty on the rows
/// that add a meaning to it.
const ITEM_LEVEL: usize = 9;
/// Item-level columns whose value goes straight to the item key of the same name.
const ITEM_KEYS: [&str; 6] = ["text", "kind", "ipa", "pos", "audio_url", "context"];

/// A problem with one cell, row or sheet, as the CLI prints it: `items!R12 (gloss): …`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CellError {
    pub location: String,
    pub message: String,
}

impl std::fmt::Display for CellError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{}: {}", self.location, self.message)
    }
}

/// Where each part of the converted JSON came from, by 1-based sheet row.
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct CellMap {
    /// Row of each key of the `pack` sheet.
    pack_rows: HashMap<String, u32>,
    /// For each item, the rows of its meanings; the first opens the item.
    items: Vec<Vec<u32>>,
}

/// A workbook converted to the import JSON.
#[derive(Debug)]
pub struct Converted {
    pub file: Value,
    pub map: CellMap,
}

impl CellMap {
    /// The cell an error at the JSON `path` of the converted file points at,
    /// such as `items!R6 (definition_translated)` for
    /// `items[0].translation.meanings[1].definition` of an item opened on row 5.
    /// A path that has no cell is returned as it is.
    pub fn locate(&self, path: &str) -> String {
        let Some(segments) = segments(path) else {
            return path.to_owned();
        };
        match segments.as_slice() {
            [Seg::Key(key)] if PACK_KEYS.contains(key) => match self.pack_rows.get(*key) {
                Some(row) => format!("{PACK_SHEET}!R{row} ({key})"),
                None => format!("{PACK_SHEET} ({key})"),
            },
            [Seg::Key("items"), Seg::Index(i), rest @ ..] => match self.items.get(*i) {
                Some(rows) => {
                    let (row, column) = item_cell(rows, rest);
                    match column {
                        Some(column) => format!("{ITEMS_SHEET}!R{row} ({column})"),
                        None => format!("{ITEMS_SHEET}!R{row}"),
                    }
                }
                None => path.to_owned(),
            },
            _ => path.to_owned(),
        }
    }
}

/// The row and column, within one item's rows, of the rest of a path after `items[i]`.
fn item_cell(rows: &[u32], rest: &[Seg]) -> (u32, Option<&'static str>) {
    let first = rows[0];
    let meaning_row = |j: &usize| rows.get(*j).copied().unwrap_or(first);
    let column = |name: &str| ITEM_COLUMNS.iter().copied().find(|c| *c == name);
    match rest {
        [Seg::Key("meanings")] => (first, Some("definition")),
        [Seg::Key("meanings"), Seg::Index(j)] => (meaning_row(j), None),
        [Seg::Key("meanings"), Seg::Index(j), Seg::Key(key), ..] => (meaning_row(j), column(key)),
        [Seg::Key("translation")] => (first, Some("gloss")),
        [Seg::Key("translation"), Seg::Key("gloss"), ..] => (first, Some("gloss")),
        [Seg::Key("translation"), Seg::Key("meanings")] => (first, Some("definition_translated")),
        [Seg::Key("translation"), Seg::Key("meanings"), Seg::Index(j)] => (meaning_row(j), None),
        [
            Seg::Key("translation"),
            Seg::Key("meanings"),
            Seg::Index(j),
            Seg::Key(key),
            ..,
        ] => {
            let translated = match *key {
                "definition" => Some("definition_translated"),
                "examples" => Some("examples_translated"),
                _ => None,
            };
            (meaning_row(j), translated)
        }
        [Seg::Key(key), ..] if ITEM_COLUMNS[..ITEM_LEVEL].contains(key) => (first, column(key)),
        _ => (first, None),
    }
}

#[derive(Debug, PartialEq, Eq)]
enum Seg<'a> {
    Key(&'a str),
    Index(usize),
}

/// Splits `items[3].translation.meanings[0]` into keys and indexes.
fn segments(path: &str) -> Option<Vec<Seg<'_>>> {
    let mut out = Vec::new();
    for part in path.split('.') {
        let mut pieces = part.split('[');
        let key = pieces.next()?;
        if key.is_empty() {
            return None;
        }
        out.push(Seg::Key(key));
        for piece in pieces {
            out.push(Seg::Index(piece.strip_suffix(']')?.parse().ok()?));
        }
    }
    Some(out)
}

/// Reads a `.xlsx` workbook into the import JSON. Errors are about the layout:
/// a missing sheet, a wrong header, an unknown or repeated key, an item-level
/// cell on a row that adds a meaning, or a cell that is not text.
pub fn read(bytes: &[u8]) -> Result<Converted, Vec<CellError>> {
    let mut book: Xlsx<_> = open_workbook_from_rs(Cursor::new(bytes)).map_err(|e| {
        vec![CellError {
            location: "file".into(),
            message: format!("is not a readable .xlsx workbook ({e})"),
        }]
    })?;
    let mut errors = Vec::new();
    let mut sheet = |name: &str, errors: &mut Vec<CellError>| {
        if !book.sheet_names().iter().any(|s| s == name) {
            errors.push(CellError {
                location: name.into(),
                message: format!("the workbook has no sheet named `{name}`"),
            });
            return None;
        }
        match book.worksheet_range(name) {
            Ok(range) => Some(range),
            Err(e) => {
                errors.push(CellError {
                    location: name.into(),
                    message: format!("cannot read the sheet ({e})"),
                });
                None
            }
        }
    };
    let pack = sheet(PACK_SHEET, &mut errors);
    let items = sheet(ITEMS_SHEET, &mut errors);

    let mut file = Map::new();
    let mut map = CellMap::default();
    if let Some(range) = &pack {
        read_pack(range, &mut file, &mut map, &mut errors);
    }
    if let Some(range) = &items {
        let list = read_items(range, &mut map, &mut errors);
        file.insert("items".into(), Value::Array(list));
    }
    if errors.is_empty() {
        Ok(Converted {
            file: Value::Object(file),
            map,
        })
    } else {
        Err(errors)
    }
}

/// The cell at a 0-based absolute position; outside the used range it is empty.
fn cell(range: &Range<Data>, row: u32, col: u32) -> &Data {
    range.get_value((row, col)).unwrap_or(&Data::Empty)
}

/// The text of a cell with `\r\n` and `\r` turned into `\n`, or the reason it
/// is not text. An empty cell reads as an empty string.
fn text(data: &Data) -> Result<String, &'static str> {
    match data {
        Data::Empty => Ok(String::new()),
        Data::String(s) => Ok(s.replace("\r\n", "\n").replace('\r', "\n")),
        Data::Int(_) | Data::Float(_) => Err("number"),
        Data::DateTime(_) | Data::DateTimeIso(_) | Data::DurationIso(_) => Err("date or time"),
        Data::Bool(_) => Err("TRUE/FALSE value"),
        Data::Error(_) => Err("formula error"),
    }
}

fn not_text(location: String, what: &str) -> CellError {
    CellError {
        location,
        message: format!(
            "is a {what}, not text: format the column as Text, then type the value again"
        ),
    }
}

/// Last used row and column (0-based), or `None` for an empty sheet.
fn extent(range: &Range<Data>) -> Option<(u32, u32)> {
    range.end()
}

fn read_pack(
    range: &Range<Data>,
    file: &mut Map<String, Value>,
    map: &mut CellMap,
    errors: &mut Vec<CellError>,
) {
    let Some((last_row, last_col)) = extent(range) else {
        return;
    };
    for r in 0..=last_row {
        let row = r + 1;
        let mut cells = Vec::new();
        for c in 0..=last_col {
            let column = column_letter(c);
            match text(cell(range, r, c)) {
                Ok(s) => cells.push(s),
                Err(what) => {
                    errors.push(not_text(format!("{PACK_SHEET}!R{row} ({column})"), what));
                    cells.push(String::new());
                }
            }
        }
        if cells.iter().all(|s| s.trim().is_empty()) {
            continue;
        }
        if let Some(extra) = cells.iter().skip(2).position(|s| !s.trim().is_empty()) {
            errors.push(CellError {
                location: format!("{PACK_SHEET}!R{row} ({})", column_letter(extra as u32 + 2)),
                message: "the pack sheet has a key in column A and its value in column B only"
                    .into(),
            });
        }
        let key = cells[0].trim();
        let value = cells.get(1).map_or("", |v| v.trim());
        if !PACK_KEYS.contains(&key) {
            errors.push(CellError {
                location: format!("{PACK_SHEET}!R{row} (A)"),
                message: format!(
                    "`{key}` is not a key of the pack sheet (expected one of {})",
                    PACK_KEYS.join(", ")
                ),
            });
            continue;
        }
        if let Some(first) = map.pack_rows.get(key) {
            errors.push(CellError {
                location: format!("{PACK_SHEET}!R{row} (A)"),
                message: format!("`{key}` is already given on row {first}"),
            });
            continue;
        }
        map.pack_rows.insert(key.to_owned(), row);
        if !value.is_empty() {
            file.insert(key.to_owned(), Value::String(value.to_owned()));
        }
    }
}

fn read_items(range: &Range<Data>, map: &mut CellMap, errors: &mut Vec<CellError>) -> Vec<Value> {
    let Some((last_row, last_col)) = extent(range) else {
        errors.push(CellError {
            location: format!("{ITEMS_SHEET}!R1"),
            message: format!(
                "the first row must be the header: {}",
                ITEM_COLUMNS.join(", ")
            ),
        });
        return Vec::new();
    };
    if !header_ok(range, last_col) {
        errors.push(CellError {
            location: format!("{ITEMS_SHEET}!R1"),
            message: format!(
                "the first row must be exactly these columns, in order from A: {}",
                ITEM_COLUMNS.join(", ")
            ),
        });
        return Vec::new();
    }

    let mut items: Vec<Map<String, Value>> = Vec::new();
    for r in 1..=last_row {
        let row = r + 1;
        let at = |column: &str| format!("{ITEMS_SHEET}!R{row} ({column})");
        let mut cells: Vec<String> = Vec::with_capacity(ITEM_COLUMNS.len());
        for (c, column) in ITEM_COLUMNS.iter().enumerate() {
            match text(cell(range, r, c as u32)) {
                Ok(s) => cells.push(s),
                Err(what) => {
                    errors.push(not_text(at(column), what));
                    cells.push(String::new());
                }
            }
        }
        for c in ITEM_COLUMNS.len() as u32..=last_col {
            let value = cell(range, r, c);
            if !matches!(text(value), Ok(ref s) if s.trim().is_empty()) {
                errors.push(CellError {
                    location: at(&column_letter(c)),
                    message: format!(
                        "is outside the {} columns of the header",
                        ITEM_COLUMNS.len()
                    ),
                });
            }
        }
        if cells.iter().all(|s| s.trim().is_empty()) {
            continue;
        }
        let get = |column: &str| {
            let i = ITEM_COLUMNS.iter().position(|c| *c == column).unwrap();
            cells[i].as_str()
        };

        if !get("text").trim().is_empty() {
            let mut item = Map::new();
            for key in ITEM_KEYS {
                put_text(&mut item, key, get(key));
            }
            put_list(&mut item, "synonyms", get("synonyms"));
            put_list(&mut item, "antonyms", get("antonyms"));
            item.insert("meanings".into(), Value::Array(Vec::new()));
            let mut translation = Map::new();
            put_text(&mut translation, "gloss", get("gloss"));
            translation.insert("meanings".into(), Value::Array(Vec::new()));
            item.insert("translation".into(), Value::Object(translation));
            items.push(item);
            map.items.push(Vec::new());
        } else {
            for column in &ITEM_COLUMNS[1..ITEM_LEVEL] {
                if !get(column).trim().is_empty() {
                    errors.push(CellError {
                        location: at(column),
                        message: "must be empty on a row without text: such a row adds a \
                                  meaning to the item above"
                            .into(),
                    });
                }
            }
            if items.is_empty() {
                errors.push(CellError {
                    location: at("text"),
                    message: "is empty, but no item above this row: the first row of an item \
                              needs its text"
                        .into(),
                });
                continue;
            }
        }
        let (Some(item), Some(rows)) = (items.last_mut(), map.items.last_mut()) else {
            continue;
        };
        rows.push(row);
        let mut meaning = Map::new();
        put_text(&mut meaning, "definition", get("definition"));
        put_list(&mut meaning, "examples", get("examples"));
        let mut translated = Map::new();
        put_text(&mut translated, "definition", get("definition_translated"));
        put_list(&mut translated, "examples", get("examples_translated"));
        if let Some(Value::Array(list)) = item.get_mut("meanings") {
            list.push(Value::Object(meaning));
        }
        if let Some(Value::Array(list)) = item
            .get_mut("translation")
            .and_then(|t| t.get_mut("meanings"))
        {
            list.push(Value::Object(translated));
        }
    }
    items.into_iter().map(Value::Object).collect()
}

fn header_ok(range: &Range<Data>, last_col: u32) -> bool {
    let names_match = ITEM_COLUMNS
        .iter()
        .enumerate()
        .all(|(c, name)| matches!(text(cell(range, 0, c as u32)), Ok(s) if s.trim() == *name));
    let nothing_after = (ITEM_COLUMNS.len() as u32..=last_col)
        .all(|c| matches!(text(cell(range, 0, c)), Ok(s) if s.trim().is_empty()));
    names_match && nothing_after
}

/// Puts a one-value cell, trimmed; an empty cell leaves the key out.
fn put_text(object: &mut Map<String, Value>, key: &str, cell: &str) {
    let value = cell.trim();
    if !value.is_empty() {
        object.insert(key.into(), Value::String(value.to_owned()));
    }
}

/// Puts a cell of one value per line: lines are trimmed and blank lines
/// dropped; an empty cell leaves the key out.
fn put_list(object: &mut Map<String, Value>, key: &str, cell: &str) {
    let values: Vec<Value> = cell
        .split('\n')
        .map(str::trim)
        .filter(|line| !line.is_empty())
        .map(|line| Value::String(line.to_owned()))
        .collect();
    if !values.is_empty() {
        object.insert(key.into(), Value::Array(values));
    }
}

/// `A`, `B`, …, `Z`, `AA`, … for a 0-based column.
fn column_letter(col: u32) -> String {
    let mut n = col + 1;
    let mut letters = Vec::new();
    while n > 0 {
        let rem = (n - 1) % 26;
        letters.push(char::from(b'A' + rem as u8));
        n = (n - 1) / 26;
    }
    letters.iter().rev().collect()
}

/// Writes an import file as a workbook with the two sheets. Every cell of both
/// sheets is formatted as Text, so a value typed later (a year, a date) stays text.
pub fn write(file: &Value) -> Result<Vec<u8>, XlsxError> {
    let text = Format::new().set_num_format("@").set_text_wrap();
    let header = Format::new().set_num_format("@").set_bold();
    let mut book = Workbook::new();

    let pack = book.add_worksheet();
    pack.set_name(PACK_SHEET)?;
    text_columns(pack, 2, &text)?;
    pack.set_column_width(0, 14)?;
    pack.set_column_width(1, 40)?;
    for (r, key) in PACK_KEYS.iter().enumerate() {
        let value = file.get(*key).and_then(Value::as_str).unwrap_or("");
        pack.write_string_with_format(r as u32, 0, *key, &header)?;
        pack.write_string_with_format(r as u32, 1, value, &text)?;
    }

    let sheet = book.add_worksheet();
    sheet.set_name(ITEMS_SHEET)?;
    text_columns(sheet, ITEM_COLUMNS.len() as u16, &text)?;
    for (c, name) in ITEM_COLUMNS.iter().enumerate() {
        sheet.write_string_with_format(0, c as u16, *name, &header)?;
        sheet.set_column_width(c as u16, 22)?;
    }
    sheet.set_freeze_panes(1, 1)?;
    let mut row: u32 = 1;
    for item in file
        .get("items")
        .and_then(Value::as_array)
        .into_iter()
        .flatten()
    {
        let source = item.get("meanings").and_then(Value::as_array);
        let translated = item
            .get("translation")
            .and_then(|t| t.get("meanings"))
            .and_then(Value::as_array);
        let count = source
            .map_or(0, Vec::len)
            .max(translated.map_or(0, Vec::len))
            .max(1);
        for j in 0..count {
            let mut values: Vec<String> = vec![String::new(); ITEM_COLUMNS.len()];
            let mut set = |column: &str, value: String| {
                let i = ITEM_COLUMNS.iter().position(|c| *c == column).unwrap();
                values[i] = value;
            };
            if j == 0 {
                for key in ITEM_KEYS {
                    set(key, cell_text(item.get(key)));
                }
                set("synonyms", cell_text(item.get("synonyms")));
                set("antonyms", cell_text(item.get("antonyms")));
                set(
                    "gloss",
                    cell_text(item.get("translation").and_then(|t| t.get("gloss"))),
                );
            }
            let meaning = source.and_then(|m| m.get(j));
            set(
                "definition",
                cell_text(meaning.and_then(|m| m.get("definition"))),
            );
            set(
                "examples",
                cell_text(meaning.and_then(|m| m.get("examples"))),
            );
            let meaning = translated.and_then(|m| m.get(j));
            set(
                "definition_translated",
                cell_text(meaning.and_then(|m| m.get("definition"))),
            );
            set(
                "examples_translated",
                cell_text(meaning.and_then(|m| m.get("examples"))),
            );
            for (c, value) in values.iter().enumerate() {
                // An empty cell is written blank so it carries the Text format too.
                if value.is_empty() {
                    sheet.write_blank(row, c as u16, &text)?;
                } else {
                    sheet.write_string_with_format(row, c as u16, value, &text)?;
                }
            }
            row += 1;
        }
    }
    book.save_to_buffer()
}

/// Formats the first `count` columns of a sheet as wrapped Text.
fn text_columns(sheet: &mut Worksheet, count: u16, format: &Format) -> Result<(), XlsxError> {
    for c in 0..count {
        sheet.set_column_format(c, format)?;
    }
    Ok(())
}

/// A JSON value as cell text: a string as it is, a list one value per line,
/// anything else (absent, `null`) empty.
fn cell_text(value: Option<&Value>) -> String {
    match value {
        Some(Value::String(s)) => s.clone(),
        Some(Value::Array(list)) => list
            .iter()
            .filter_map(Value::as_str)
            .collect::<Vec<_>>()
            .join("\n"),
        _ => String::new(),
    }
}

#[cfg(test)]
pub mod tests;
