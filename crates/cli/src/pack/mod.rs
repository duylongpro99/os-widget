//! `os-widget pack`: create and inspect language packs, write import templates,
//! and import `.json` or `.xlsx` files of pre-translated items.
//!
//! Importing is the only way items enter a pack. The server's `pack_import` is
//! the one validator of the import format: this command only turns an Excel
//! workbook into the same JSON, sends it, and shows the errors the server
//! returns, at the cell they came from for a workbook.

pub mod client;
pub mod xlsx;

#[cfg(test)]
mod fake_server;
#[cfg(test)]
mod tests;

use std::path::{Path, PathBuf};

use clap::{Args, Subcommand};
use serde_json::{Value, json};

use crate::{EXIT_INVALID, Report, error_report, resolve_server, resolve_token, snippet};
use client::{Answer, Client};

/// The `format` every import file declares.
pub const FORMAT: &str = "os-widget/pack-import@1";

#[derive(Debug, Args)]
pub struct PackArgs {
    /// Server URL; overrides OS_WIDGET_SERVER.
    #[arg(long, value_name = "URL", global = true)]
    pub server: Option<String>,

    #[command(subcommand)]
    pub command: PackCommand,
}

#[derive(Debug, Subcommand)]
pub enum PackCommand {
    /// List every pack with its direction, status and item count.
    List,

    /// Show one pack with its item and translation counts and its sources.
    Status { slug: String },

    /// Create a draft pack.
    Create(CreateArgs),

    /// Set the languages a pack is translated into, such as `vi,ja`.
    Targets {
        slug: String,
        /// Comma-separated language codes.
        #[arg(value_name = "LANGS", value_delimiter = ',', required = true)]
        langs: Vec<String>,
    },

    /// Make a pack visible to users.
    Publish { slug: String },

    /// Turn a pack back into a draft.
    Unpublish { slug: String },

    /// Write an import template with one word, one idiom and one collocation.
    ///
    /// PATH ends in `.xlsx` or `.json`. With --pack, the header names that pack,
    /// its source language and its first target language.
    Template {
        #[arg(value_name = "PATH")]
        path: PathBuf,
        /// Fill the header from this pack.
        #[arg(long, value_name = "SLUG")]
        pack: Option<String>,
    },

    /// Import a `.json` or `.xlsx` file into the pack its header names.
    ///
    /// The whole file is checked by the server; one bad item rejects the file
    /// and every error is listed (by cell for a workbook). Exits 2 on errors.
    Import {
        #[arg(value_name = "FILE")]
        path: PathBuf,
        /// Check the file and count what would change, without writing.
        #[arg(long)]
        dry_run: bool,
    },
}

#[derive(Debug, Args)]
pub struct CreateArgs {
    slug: String,
    /// Display name of the pack.
    #[arg(long)]
    name: String,
    /// Language code of the items, such as `en`.
    #[arg(long = "source", value_name = "LANG")]
    source_lang: String,
    /// Comma-separated language codes the items are translated into.
    #[arg(
        long = "target",
        value_name = "LANGS",
        value_delimiter = ',',
        required = true
    )]
    target_langs: Vec<String>,
    /// Where the content comes from, as `name|url|license` (url and license may
    /// be left empty). May be given more than once.
    #[arg(long, value_name = "NOTE")]
    source_note: Vec<String>,
}

/// `os-widget pack …` with the server and token from the environment.
pub fn run(args: PackArgs) -> Report {
    let server = args.server;
    execute(args.command, || {
        let server = resolve_server(server, std::env::var(crate::SERVER_ENV).ok())?;
        let token = resolve_token(std::env::var(crate::TOKEN_ENV).ok())?;
        Ok(Client::new(server, token))
    })
}

/// Runs one command; `connect` is called only by commands that need the server.
fn execute(command: PackCommand, connect: impl FnOnce() -> Result<Client, String>) -> Report {
    let client = || connect().map_err(Report::failure);
    match command {
        PackCommand::List => with(client(), |c| list(&c)),
        PackCommand::Status { slug } => with(client(), |c| status(&c, &slug)),
        PackCommand::Create(args) => match new_pack(&args) {
            Ok(pack) => with(client(), |c| created(c.create(&pack))),
            Err(report) => report,
        },
        PackCommand::Targets { slug, langs } => with(client(), |c| {
            changed(c.update(&slug, &json!({ "target_langs": langs })), &slug)
        }),
        PackCommand::Publish { slug } => with(client(), |c| {
            changed(c.update(&slug, &json!({ "status": "published" })), &slug)
        }),
        PackCommand::Unpublish { slug } => with(client(), |c| {
            changed(c.update(&slug, &json!({ "status": "draft" })), &slug)
        }),
        PackCommand::Template { path, pack } => template(&path, pack.as_deref(), client),
        PackCommand::Import { path, dry_run } => import(&path, dry_run, client),
    }
}

fn with(client: Result<Client, Report>, f: impl FnOnce(Client) -> Report) -> Report {
    match client {
        Ok(client) => f(client),
        Err(report) => report,
    }
}

// --- list, status, create, update ---

fn list(client: &Client) -> Report {
    let answer = match client.list() {
        Ok(answer) => answer,
        Err(message) => return Report::failure(message),
    };
    if answer.status != 200 {
        return error_report("pack", answer.status, &answer.body);
    }
    match answer.json() {
        Some(Value::Array(packs)) if packs.is_empty() => Report::ok("no packs".into()),
        Some(Value::Array(packs)) => Report::ok(pack_table(&packs)),
        _ => unexpected(&answer),
    }
}

fn status(client: &Client, slug: &str) -> Report {
    match client.info(slug) {
        Ok(answer) => pack_answer(answer, 200, slug),
        Err(message) => Report::failure(message),
    }
}

/// The body of `POST /packs` from the flags, or the report for a bad `--source-note`.
fn new_pack(args: &CreateArgs) -> Result<Value, Report> {
    let mut sources = Vec::new();
    for note in &args.source_note {
        let mut parts = note.splitn(3, '|').map(str::trim);
        let name = parts.next().unwrap_or_default();
        if name.is_empty() {
            return Err(Report::rejected(
                "pack",
                format!("--source-note `{note}`: needs a name before the first `|`"),
            ));
        }
        let mut source = serde_json::Map::new();
        source.insert("name".into(), json!(name));
        for key in ["url", "license"] {
            match parts.next() {
                Some(value) if !value.is_empty() => {
                    source.insert(key.into(), json!(value));
                }
                _ => {}
            }
        }
        sources.push(Value::Object(source));
    }
    Ok(json!({
        "slug": args.slug,
        "name": args.name,
        "source_lang": args.source_lang,
        "target_langs": args.target_langs,
        "sources": sources,
    }))
}

fn created(answer: Result<Answer, String>) -> Report {
    match answer {
        Ok(answer) if answer.status == 409 => Report::failure("a pack with this slug exists"),
        Ok(answer) => pack_answer(answer, 201, ""),
        Err(message) => Report::failure(message),
    }
}

fn changed(answer: Result<Answer, String>, slug: &str) -> Report {
    match answer {
        Ok(answer) => pack_answer(answer, 200, slug),
        Err(message) => Report::failure(message),
    }
}

/// Prints the pack an answer carries when its status is `ok`; maps the rest.
fn pack_answer(answer: Answer, ok: u16, slug: &str) -> Report {
    if answer.status == 404 {
        return Report::failure(format!("no pack has the slug {slug}"));
    }
    if answer.status != ok {
        return error_report("pack", answer.status, &answer.body);
    }
    match answer.json() {
        Some(pack @ Value::Object(_)) => Report::ok(pack_details(&pack)),
        _ => unexpected(&answer),
    }
}

fn unexpected(answer: &Answer) -> Report {
    Report::failure(format!(
        "HTTP {}: unexpected response: {}",
        answer.status,
        snippet(&answer.body)
    ))
}

fn text<'a>(value: &'a Value, key: &str) -> &'a str {
    value.get(key).and_then(Value::as_str).unwrap_or("?")
}

fn count(value: &Value, path: &[&str]) -> u64 {
    path.iter()
        .try_fold(value, |v, key| v.get(key))
        .and_then(Value::as_u64)
        .unwrap_or(0)
}

/// `en → vi, ja`, or `en → (none)` for a pack without targets.
fn direction(pack: &Value) -> String {
    let targets: Vec<&str> = pack
        .get("target_langs")
        .and_then(Value::as_array)
        .map(|langs| langs.iter().filter_map(Value::as_str).collect())
        .unwrap_or_default();
    let targets = if targets.is_empty() {
        "(none)".to_owned()
    } else {
        targets.join(", ")
    };
    format!("{} → {targets}", text(pack, "source_lang"))
}

/// One line per pack, in aligned columns.
fn pack_table(packs: &[Value]) -> String {
    let rows: Vec<[String; 5]> = packs
        .iter()
        .map(|p| {
            [
                text(p, "slug").to_owned(),
                text(p, "name").to_owned(),
                direction(p),
                text(p, "status").to_owned(),
                format!("{} items", count(p, &["counts", "words", "total"])),
            ]
        })
        .collect();
    let width = |i: usize| rows.iter().map(|r| r[i].chars().count()).max().unwrap_or(0);
    let widths: Vec<usize> = (0..4).map(width).collect();
    rows.iter()
        .map(|r| {
            let mut line = String::new();
            for (i, cell) in r.iter().enumerate() {
                line.push_str(cell);
                if i < 4 {
                    let pad = widths[i] - cell.chars().count() + 2;
                    line.push_str(&" ".repeat(pad));
                }
            }
            line
        })
        .collect::<Vec<_>>()
        .join("\n")
}

/// The pack with its counts per language and its sources.
fn pack_details(pack: &Value) -> String {
    let mut out = vec![
        format!("{} ({})", text(pack, "slug"), text(pack, "name")),
        format!("direction:    {}", direction(pack)),
        format!("status:       {}", text(pack, "status")),
        format!(
            "items:        {}",
            count(pack, &["counts", "words", "total"])
        ),
    ];
    let translations = pack
        .get("counts")
        .and_then(|c| c.get("translations"))
        .and_then(Value::as_object);
    if let Some(langs) = translations.filter(|l| !l.is_empty()) {
        out.push("translations:".into());
        for (lang, counts) in langs {
            out.push(format!(
                "  {lang}: done {}, pending {}, failed {}",
                count(counts, &["done"]),
                count(counts, &["pending"]),
                count(counts, &["failed"])
            ));
        }
    }
    let sources = pack.get("sources").and_then(Value::as_array);
    if let Some(sources) = sources.filter(|s| !s.is_empty()) {
        out.push("sources:".into());
        for source in sources {
            let parts: Vec<&str> = ["name", "url", "license"]
                .iter()
                .filter_map(|k| source.get(*k).and_then(Value::as_str))
                .collect();
            out.push(format!("  {}", parts.join(" | ")));
        }
    }
    out.join("\n")
}

// --- template ---

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum FileKind {
    Json,
    Xlsx,
}

fn file_kind(path: &Path) -> Option<FileKind> {
    match path.extension()?.to_str()?.to_ascii_lowercase().as_str() {
        "json" => Some(FileKind::Json),
        "xlsx" => Some(FileKind::Xlsx),
        _ => None,
    }
}

fn unsupported(path: &Path) -> Report {
    Report {
        stdout: None,
        stderr: Some(format!(
            "{}: the file must end in .xlsx or .json",
            path.display()
        )),
        code: EXIT_INVALID,
    }
}

/// The header of a template: the pack's when one is given, else placeholders.
fn template_header(pack: Option<&Value>) -> Result<(String, String, String), Report> {
    let Some(pack) = pack else {
        return Ok(("my-pack".into(), "en".into(), "vi".into()));
    };
    let target = pack
        .get("target_langs")
        .and_then(Value::as_array)
        .and_then(|langs| langs.first())
        .and_then(Value::as_str);
    let Some(target) = target else {
        return Err(Report::failure(format!(
            "pack {} has no target language: run `os-widget pack targets {} <langs>` first",
            text(pack, "slug"),
            text(pack, "slug")
        )));
    };
    Ok((
        text(pack, "slug").to_owned(),
        text(pack, "source_lang").to_owned(),
        target.to_owned(),
    ))
}

/// A complete import file: the header and one word, one idiom and one collocation.
pub fn template_file(pack: &str, source_lang: &str, target_lang: &str) -> Value {
    json!({
        "format": FORMAT,
        "pack": pack,
        "source_lang": source_lang,
        "target_lang": target_lang,
        "origin": "Name of the book, course or list",
        "items": [
            {
                "text": "serendipity",
                "kind": "word",
                "ipa": "/ˌser.ənˈdɪp.ə.ti/",
                "pos": "noun",
                "context": "Their meeting was pure serendipity.",
                "synonyms": ["chance", "fluke"],
                "meanings": [
                    { "definition": "the luck of finding good things by chance", "examples": ["It was serendipity that we met."] },
                    { "definition": "an instance of such luck" }
                ],
                "translation": {
                    "gloss": "sự tình cờ may mắn",
                    "meanings": [
                        { "definition": "sự may mắn tìm thấy điều tốt một cách tình cờ", "examples": ["Chúng tôi gặp nhau thật tình cờ may mắn."] },
                        { "definition": "một lần may mắn như thế" }
                    ]
                }
            },
            {
                "text": "break the ice",
                "kind": "idiom",
                "context": "He told a joke to break the ice.",
                "meanings": [
                    { "definition": "to make people feel more relaxed", "examples": ["A game will break the ice."] }
                ],
                "translation": {
                    "gloss": "phá vỡ sự ngại ngùng",
                    "meanings": [
                        { "definition": "làm mọi người bớt ngại ngùng", "examples": ["Một trò chơi sẽ phá vỡ sự ngại ngùng."] }
                    ]
                }
            },
            {
                "text": "heavy rain",
                "kind": "collocation",
                "meanings": [
                    { "definition": "rain that falls in large amounts", "examples": ["Heavy rain caused flooding.", "We drove through heavy rain."] }
                ],
                "translation": {
                    "gloss": "mưa to",
                    "meanings": [
                        { "definition": "mưa rơi với lượng lớn", "examples": ["Mưa to gây ngập lụt.", "Chúng tôi lái xe qua cơn mưa to."] }
                    ]
                }
            }
        ]
    })
}

fn template(
    path: &Path,
    pack: Option<&str>,
    client: impl FnOnce() -> Result<Client, Report>,
) -> Report {
    let Some(kind) = file_kind(path) else {
        return unsupported(path);
    };
    if path.exists() {
        return Report::failure(format!(
            "{} already exists; remove it or choose another path",
            path.display()
        ));
    }
    let info = match pack {
        None => None,
        Some(slug) => {
            let answer = match client().and_then(|c| c.info(slug).map_err(Report::failure)) {
                Ok(answer) => answer,
                Err(report) => return report,
            };
            if answer.status == 404 {
                return Report::failure(format!("no pack has the slug {slug}"));
            }
            if answer.status != 200 {
                return error_report("pack", answer.status, &answer.body);
            }
            match answer.json() {
                Some(pack @ Value::Object(_)) => Some(pack),
                _ => return unexpected(&answer),
            }
        }
    };
    let (slug, source, target) = match template_header(info.as_ref()) {
        Ok(header) => header,
        Err(report) => return report,
    };
    let file = template_file(&slug, &source, &target);
    let bytes = match kind {
        FileKind::Json => serde_json::to_vec_pretty(&file)
            .map(|mut b| {
                b.push(b'\n');
                b
            })
            .map_err(|e| e.to_string()),
        FileKind::Xlsx => xlsx::write(&file).map_err(|e| e.to_string()),
    };
    match bytes {
        Ok(bytes) => save(path, &bytes, &slug, &source, &target),
        Err(e) => Report::failure(format!("cannot build the template: {e}")),
    }
}

fn save(path: &Path, bytes: &[u8], slug: &str, source: &str, target: &str) -> Report {
    match std::fs::write(path, bytes) {
        Ok(()) => Report::ok(format!(
            "wrote {} for pack {slug} ({source} → {target}): fill it, then run \
             `os-widget pack import {} --dry-run`",
            path.display(),
            path.display()
        )),
        Err(e) => Report::failure(format!("cannot write {}: {e}", path.display())),
    }
}

// --- import ---

/// An import file ready to send: its JSON bytes, its header and, for a
/// workbook, where each item came from.
struct Prepared {
    body: Vec<u8>,
    file: Value,
    map: Option<xlsx::CellMap>,
}

impl Prepared {
    /// Where an error at a JSON path points: a cell for a workbook, the path for JSON.
    fn locate(&self, path: &str) -> String {
        match &self.map {
            _ if path.is_empty() => "file".into(),
            Some(map) => map.locate(path),
            None => path.to_owned(),
        }
    }
}

/// Exit 2 with every error of the file, one per line; `total` counts errors
/// the server left out of its list too.
fn invalid_file(total: usize, lines: Vec<String>) -> Report {
    let mut stderr = vec![format!(
        "invalid import file: {total} error{}",
        if total == 1 { "" } else { "s" }
    )];
    stderr.extend(lines.into_iter().map(|l| format!("  {l}")));
    Report {
        stdout: None,
        stderr: Some(stderr.join("\n")),
        code: EXIT_INVALID,
    }
}

fn one_error(line: String) -> Report {
    invalid_file(1, vec![line])
}

/// Reads the file and converts a workbook; errors here mean nothing is sent.
fn prepare(path: &Path) -> Result<Prepared, Report> {
    let kind = file_kind(path).ok_or_else(|| unsupported(path))?;
    let bytes = std::fs::read(path)
        .map_err(|e| Report::failure(format!("cannot read {}: {e}", path.display())))?;
    match kind {
        FileKind::Json => match serde_json::from_slice::<Value>(&bytes) {
            Ok(file) => Ok(Prepared {
                body: bytes,
                file,
                map: None,
            }),
            Err(e) => Err(one_error(format!("file: is not valid JSON ({e})"))),
        },
        FileKind::Xlsx => match xlsx::read(&bytes) {
            Ok(converted) => Ok(Prepared {
                body: serde_json::to_vec(&converted.file).unwrap_or_default(),
                file: converted.file,
                map: Some(converted.map),
            }),
            Err(errors) => Err(invalid_file(
                errors.len(),
                errors.iter().map(ToString::to_string).collect(),
            )),
        },
    }
}

/// The pack slug the file's header names; the import goes to that pack.
fn file_slug(prepared: &Prepared) -> Result<String, Report> {
    let at = prepared.locate("pack");
    match prepared.file.get("pack").and_then(Value::as_str) {
        Some(slug) if is_slug(slug) => Ok(slug.to_owned()),
        Some(slug) => Err(one_error(format!(
            "{at}: `{slug}` is not a pack slug (lower-case letters, digits and hyphens)"
        ))),
        None => Err(one_error(format!(
            "{at}: is required: the slug of the pack to import into"
        ))),
    }
}

/// The check of `language_packs.slug`; the URL path needs a valid slug.
fn is_slug(s: &str) -> bool {
    let bytes = s.as_bytes();
    let allowed = |b: &u8| b.is_ascii_lowercase() || b.is_ascii_digit() || *b == b'-';
    (1..=63).contains(&bytes.len()) && bytes[0] != b'-' && bytes.iter().all(allowed)
}

fn import(path: &Path, dry_run: bool, client: impl FnOnce() -> Result<Client, Report>) -> Report {
    let prepared = match prepare(path) {
        Ok(prepared) => prepared,
        Err(report) => return report,
    };
    let slug = match file_slug(&prepared) {
        Ok(slug) => slug,
        Err(report) => return report,
    };
    let client = match client() {
        Ok(client) => client,
        Err(report) => return report,
    };
    match client.import(&slug, dry_run, prepared.body.clone()) {
        Ok(answer) => import_report(&answer, &prepared, &slug),
        Err(message) => Report::failure(message),
    }
}

/// Turns the answer of `POST /packs/{slug}/import` into what the command prints.
fn import_report(answer: &Answer, prepared: &Prepared, slug: &str) -> Report {
    let json = answer.json();
    match answer.status {
        200 => match json {
            Some(result) if result.get("added").is_some() => Report {
                stdout: Some(summary(&result)),
                stderr: reset_warning(&result),
                code: 0,
            },
            _ => unexpected(answer),
        },
        422 => {
            let errors = json
                .as_ref()
                .and_then(|v| v.get("errors"))
                .and_then(Value::as_array);
            let Some(errors) = errors else {
                return unexpected(answer);
            };
            let lines: Vec<String> = errors
                .iter()
                .map(|e| {
                    let path = e.get("path").and_then(Value::as_str).unwrap_or("");
                    let message = e.get("message").and_then(Value::as_str).unwrap_or("?");
                    format!("{}: {message}", prepared.locate(path))
                })
                .collect();
            let more = json
                .as_ref()
                .and_then(|v| v.get("more"))
                .and_then(Value::as_u64)
                .unwrap_or(0) as usize;
            let total = lines.len() + more;
            let mut lines = lines;
            if more > 0 {
                lines.push(format!("… and {more} more"));
            }
            invalid_file(total, lines)
        }
        404 => one_error(format!(
            "{}: no pack has the slug {slug} (create it with `os-widget pack create`)",
            prepared.locate("pack")
        )),
        413 => one_error(
            "file: is larger than the 5 MB the server takes; split it into smaller files".into(),
        ),
        status => error_report("import file", status, &answer.body),
    }
}

/// A warning when the import sends translations into other languages back to
/// pending: the source part of their items differs from what the pack holds,
/// which a file for a second target language easily causes by accident.
fn reset_warning(result: &Value) -> Option<String> {
    let reset = count(result, &["other_langs_reset"]);
    if reset == 0 {
        return None;
    }
    let (verb, s) = match (result.get("dry_run").and_then(Value::as_bool), reset) {
        (Some(true), 1) => ("would go", ""),
        (Some(true), _) => ("would go", "s"),
        (_, 1) => ("went", ""),
        _ => ("went", "s"),
    };
    Some(format!(
        "warning: {reset} translation{s} into other languages {verb} back to pending, because \
         the source part of {} differs from the pack. A file for another target language must \
         repeat the source columns exactly; import those languages again to restore them.",
        if reset == 1 {
            "its item"
        } else {
            "their items"
        }
    ))
}

fn summary(result: &Value) -> String {
    let n = |key: &str| count(result, &[key]);
    if result.get("dry_run").and_then(Value::as_bool) == Some(true) {
        format!(
            "dry run, nothing written: would add {}, update {}, leave {} unchanged, reset {} other-language translations",
            n("added"),
            n("updated"),
            n("unchanged"),
            n("other_langs_reset")
        )
    } else {
        format!(
            "added {}, updated {}, unchanged {}, other-language translations reset {}",
            n("added"),
            n("updated"),
            n("unchanged"),
            n("other_langs_reset")
        )
    }
}
