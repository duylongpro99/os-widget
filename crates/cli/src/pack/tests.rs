use std::path::PathBuf;
use std::sync::atomic::{AtomicUsize, Ordering};

use clap::Parser;
use serde_json::{Value, json};

use super::fake_server::FakeServer;
use super::xlsx::tests::{canonical, fixtures_dir};
use super::*;
use crate::{Cli, Command};

const TOKEN: &str = "test-publish-token";

/// Parses `os-widget pack ARGS`.
fn parse(args: &[&str]) -> Result<PackCommand, clap::Error> {
    let argv = ["os-widget", "pack"].iter().chain(args);
    Cli::try_parse_from(argv).map(|cli| match cli.command {
        Command::Pack(args) => args.command,
        Command::Publish(_) => unreachable!("pack was asked for"),
    })
}

/// Runs `os-widget pack ARGS` against `server`.
fn run_on(server: &FakeServer, args: &[&str]) -> Report {
    let url = server.url.clone();
    execute(parse(args).unwrap(), move || {
        Ok(Client::new(url, TOKEN.to_owned()))
    })
}

/// Runs a command that must not need the server.
fn run_offline(args: &[&str]) -> Report {
    execute(parse(args).unwrap(), || {
        panic!("this command needs no server")
    })
}

/// A server that answers every request with `status` and `body`.
fn answering(status: u16, body: Value) -> FakeServer {
    let body = body.to_string();
    FakeServer::start(move |_| (status, body.clone()))
}

/// A fresh empty directory for files a test writes.
fn temp_dir() -> PathBuf {
    static NEXT: AtomicUsize = AtomicUsize::new(0);
    let dir = std::env::temp_dir().join(format!(
        "os-widget-pack-test-{}-{}",
        std::process::id(),
        NEXT.fetch_add(1, Ordering::SeqCst)
    ));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn english() -> Value {
    json!({
        "slug": "english",
        "name": "English",
        "source_lang": "en",
        "target_langs": ["vi", "ja"],
        "status": "published",
        "sources": [{ "name": "Oxford", "url": "https://example.com", "license": "CC BY" }],
        "counts": {
            "words": { "total": 3, "pending": 0, "done": 3, "failed": 0 },
            "translations": {
                "ja": { "done": 0, "pending": 2, "failed": 0 },
                "vi": { "done": 3, "pending": 0, "failed": 0 }
            }
        }
    })
}

fn stderr(report: &Report) -> &str {
    report.stderr.as_deref().unwrap_or("")
}

// --- pack management ---

#[test]
fn list_prints_one_aligned_line_per_pack_with_the_publish_token() {
    let mut draft = english();
    draft["slug"] = json!("ja-basics");
    draft["name"] = json!("日本語");
    draft["source_lang"] = json!("ja");
    draft["target_langs"] = json!([]);
    draft["status"] = json!("draft");
    draft["counts"]["words"]["total"] = json!(0);
    let server = answering(200, json!([english(), draft]));

    let report = run_on(&server, &["list"]);
    assert_eq!(report.code, 0, "{report:?}");
    assert_eq!(
        report.stdout.as_deref(),
        Some(
            "english    English  en → vi, ja  published  3 items\n\
             ja-basics  日本語      ja → (none)  draft      0 items"
        )
    );
    let request = &server.requests()[0];
    assert_eq!(
        (request.method.as_str(), request.path.as_str()),
        ("GET", "/packs")
    );
    assert_eq!(
        request.authorization.as_deref(),
        Some("Bearer test-publish-token")
    );
}

#[test]
fn status_shows_direction_counts_per_language_and_sources() {
    let server = answering(200, english());
    let report = run_on(&server, &["status", "english"]);
    assert_eq!(
        report.stdout.as_deref(),
        Some(
            "english (English)\n\
             direction:    en → vi, ja\n\
             status:       published\n\
             items:        3\n\
             translations:\n  \
               ja: done 0, pending 2, failed 0\n  \
               vi: done 3, pending 0, failed 0\n\
             sources:\n  \
               Oxford | https://example.com | CC BY"
        )
    );
    assert_eq!(server.requests()[0].path, "/packs/english");
}

#[test]
fn status_of_an_unknown_pack_exits_1() {
    let server = answering(404, json!({ "error": "pack not found" }));
    let report = run_on(&server, &["status", "nope"]);
    assert_eq!(report.code, 1);
    assert_eq!(stderr(&report), "no pack has the slug nope");
}

#[test]
fn create_posts_the_pack_with_its_sources() {
    let server = FakeServer::start(|_| (201, english().to_string()));
    let report = run_on(
        &server,
        &[
            "create",
            "english",
            "--name",
            "English",
            "--source",
            "en",
            "--target",
            "vi,ja",
            "--source-note",
            "Oxford | https://example.com | CC BY",
            "--source-note",
            "My notes",
        ],
    );
    assert_eq!(report.code, 0, "{report:?}");
    assert!(report.stdout.unwrap().starts_with("english (English)\n"));
    let request = &server.requests()[0];
    assert_eq!(
        (request.method.as_str(), request.path.as_str()),
        ("POST", "/packs")
    );
    assert_eq!(request.content_type.as_deref(), Some("application/json"));
    assert_eq!(
        serde_json::from_str::<Value>(&request.body).unwrap(),
        json!({
            "slug": "english", "name": "English", "source_lang": "en",
            "target_langs": ["vi", "ja"],
            "sources": [
                { "name": "Oxford", "url": "https://example.com", "license": "CC BY" },
                { "name": "My notes" }
            ]
        })
    );
}

#[test]
fn create_maps_a_taken_slug_and_a_refused_value() {
    let args = [
        "create", "english", "--name", "E", "--source", "en", "--target", "vi",
    ];
    let taken = run_on(&answering(409, json!({ "error": "pack exists" })), &args);
    assert_eq!(
        (taken.code, stderr(&taken)),
        (1, "a pack with this slug exists")
    );

    let refused = run_on(
        &answering(
            400,
            json!({ "error": "invalid pack", "message": "violates check language_packs_source_lang_check" }),
        ),
        &args,
    );
    assert_eq!(refused.code, 2);
    assert_eq!(
        stderr(&refused),
        "invalid pack: violates check language_packs_source_lang_check"
    );
}

#[test]
fn create_needs_a_name_source_and_target_and_a_named_source_note() {
    assert!(parse(&["create", "x", "--source", "en", "--target", "vi"]).is_err());
    assert!(parse(&["create", "x", "--name", "X", "--target", "vi"]).is_err());
    assert!(parse(&["create", "x", "--name", "X", "--source", "en"]).is_err());
    let report = run_offline(&[
        "create",
        "x",
        "--name",
        "X",
        "--source",
        "en",
        "--target",
        "vi",
        "--source-note",
        "|https://x",
    ]);
    assert_eq!(report.code, 2);
    assert!(stderr(&report).contains("needs a name"));
}

#[test]
fn targets_publish_and_unpublish_patch_the_pack() {
    for (args, body) in [
        (
            &["targets", "english", "vi,ja"][..],
            json!({ "target_langs": ["vi", "ja"] }),
        ),
        (
            &["publish", "english"][..],
            json!({ "status": "published" }),
        ),
        (&["unpublish", "english"][..], json!({ "status": "draft" })),
    ] {
        let server = answering(200, english());
        let report = run_on(&server, args);
        assert_eq!(report.code, 0, "{args:?}: {report:?}");
        let request = &server.requests()[0];
        assert_eq!(
            (request.method.as_str(), request.path.as_str()),
            ("PATCH", "/packs/english")
        );
        assert_eq!(serde_json::from_str::<Value>(&request.body).unwrap(), body);
    }
    let missing = run_on(
        &answering(404, json!({ "error": "pack not found" })),
        &["publish", "nope"],
    );
    assert_eq!(
        (missing.code, stderr(&missing)),
        (1, "no pack has the slug nope")
    );
    assert!(parse(&["targets", "english"]).is_err());
}

#[test]
fn auth_failures_exit_1_with_a_hint_for_every_route() {
    for (status, hint) in [
        (401, "(check OS_WIDGET_PUBLISH_TOKEN)"),
        (403, "is not a publish token"),
    ] {
        let server = answering(status, json!({ "error": "denied" }));
        for args in [
            &["list"][..],
            &["status", "english"],
            &["publish", "english"],
        ] {
            let report = run_on(&server, args);
            assert_eq!(report.code, 1, "{args:?}");
            assert!(
                stderr(&report).starts_with(&format!("HTTP {status}: denied"))
                    && stderr(&report).contains(hint),
                "{args:?}: {report:?}"
            );
        }
    }
}

#[test]
fn a_server_command_without_a_server_or_token_exits_1() {
    let report = execute(parse(&["list"]).unwrap(), || {
        Err("missing publish token: set OS_WIDGET_PUBLISH_TOKEN".into())
    });
    assert_eq!(
        (report.code, stderr(&report)),
        (1, "missing publish token: set OS_WIDGET_PUBLISH_TOKEN")
    );
}

// --- template ---

#[test]
fn a_json_template_has_a_word_an_idiom_and_a_collocation_and_needs_no_server() {
    let path = temp_dir().join("t.json");
    let report = run_offline(&["template", path.to_str().unwrap()]);
    assert_eq!(report.code, 0, "{report:?}");
    let file: Value = serde_json::from_slice(&std::fs::read(&path).unwrap()).unwrap();
    assert_eq!(file["format"], FORMAT);
    assert_eq!(file["pack"], "my-pack");
    let kinds: Vec<&str> = file["items"]
        .as_array()
        .unwrap()
        .iter()
        .map(|i| i["kind"].as_str().unwrap())
        .collect();
    assert_eq!(kinds, ["word", "idiom", "collocation"]);
    // Each item is a valid card once mapped as the server maps it.
    for item in file["items"].as_array().unwrap() {
        let mut body = item.clone();
        let body = body.as_object_mut().unwrap();
        let text = body.remove("text").unwrap();
        body.insert("word".into(), text);
        let translation = body.remove("translation").unwrap();
        body.insert("translations".into(), json!({ "vi": translation }));
        let vocab: envelope::VocabBody =
            serde_json::from_value(Value::Object(body.clone())).unwrap();
        envelope::check_vocab(&vocab, "").unwrap();
    }
}

#[test]
fn an_xlsx_template_takes_its_header_from_the_pack() {
    let server = answering(200, english());
    let path = temp_dir().join("t.xlsx");
    let report = run_on(
        &server,
        &["template", path.to_str().unwrap(), "--pack", "english"],
    );
    assert_eq!(report.code, 0, "{report:?}");
    assert_eq!(server.requests()[0].path, "/packs/english");
    let converted = xlsx::read(&std::fs::read(&path).unwrap()).unwrap();
    assert_eq!(
        converted.file,
        canonical(&template_file("english", "en", "vi"))
    );
}

#[test]
fn a_template_needs_a_pack_with_a_target_and_a_new_known_path() {
    let mut no_target = english();
    no_target["target_langs"] = json!([]);
    let dir = temp_dir();
    let report = run_on(
        &answering(200, no_target),
        &[
            "template",
            dir.join("a.xlsx").to_str().unwrap(),
            "--pack",
            "english",
        ],
    );
    assert_eq!(report.code, 1);
    assert!(stderr(&report).contains("has no target language"));

    let existing = dir.join("b.json");
    std::fs::write(&existing, "keep").unwrap();
    let report = run_offline(&["template", existing.to_str().unwrap()]);
    assert_eq!(report.code, 1);
    assert!(stderr(&report).contains("already exists"));
    assert_eq!(std::fs::read_to_string(&existing).unwrap(), "keep");

    let report = run_offline(&["template", dir.join("c.csv").to_str().unwrap()]);
    assert_eq!(report.code, 2);
    assert!(stderr(&report).ends_with("the file must end in .xlsx or .json"));
}

// --- import ---

fn fixture_path(name: &str) -> PathBuf {
    fixtures_dir().join(name)
}

fn counts(dry_run: bool) -> Value {
    json!({ "added": 2, "updated": 1, "unchanged": 4, "other_langs_reset": 1, "dry_run": dry_run })
}

#[test]
fn a_json_import_sends_the_file_as_it_is_to_the_pack_of_its_header() {
    let path = fixture_path("valid/word.json");
    let server = answering(200, counts(true));
    let report = run_on(&server, &["import", path.to_str().unwrap(), "--dry-run"]);
    assert_eq!(report.code, 0, "{report:?}");
    assert_eq!(
        report.stdout.as_deref(),
        Some(
            "dry run, nothing written: would add 2, update 1, leave 4 unchanged, reset 1 other-language translations"
        )
    );
    let request = &server.requests()[0];
    assert_eq!(
        (request.method.as_str(), request.path.as_str()),
        ("POST", "/packs/english/import?dry_run=true")
    );
    assert_eq!(
        request.authorization.as_deref(),
        Some("Bearer test-publish-token")
    );
    assert_eq!(request.content_type.as_deref(), Some("application/json"));
    assert_eq!(request.body, std::fs::read_to_string(&path).unwrap());
    assert_eq!(
        report.stderr.as_deref(),
        Some(
            "warning: 1 translation into other languages would go back to pending, because the \
             source part of its item differs from the pack. A file for another target language \
             must repeat the source columns exactly; import those languages again to restore them."
        )
    );
}

#[test]
fn an_import_warns_only_when_other_languages_are_reset() {
    let path = fixture_path("valid/word.json");
    let none = json!({ "added": 1, "updated": 0, "unchanged": 0, "other_langs_reset": 0, "dry_run": false });
    let report = run_on(&answering(200, none), &["import", path.to_str().unwrap()]);
    assert_eq!((report.code, report.stderr), (0, None));

    let three = json!({ "added": 0, "updated": 3, "unchanged": 0, "other_langs_reset": 3, "dry_run": false });
    let report = run_on(&answering(200, three), &["import", path.to_str().unwrap()]);
    assert_eq!(report.code, 0);
    assert!(
        report.stderr.as_deref().is_some_and(|e| e.starts_with(
            "warning: 3 translations into other languages went back to pending, because the \
             source part of their items differs"
        )),
        "{report:?}"
    );
}

#[test]
fn an_xlsx_import_sends_the_converted_json_and_always_names_dry_run() {
    let file: Value =
        serde_json::from_slice(&std::fs::read(fixture_path("valid/mixed.json")).unwrap()).unwrap();
    let path = temp_dir().join("mixed.xlsx");
    std::fs::write(&path, xlsx::write(&file).unwrap()).unwrap();
    let server = answering(200, counts(false));
    let report = run_on(&server, &["import", path.to_str().unwrap()]);
    assert_eq!(
        report.stdout.as_deref(),
        Some("added 2, updated 1, unchanged 4, other-language translations reset 1")
    );
    let request = &server.requests()[0];
    assert_eq!(request.path, "/packs/english/import?dry_run=false");
    assert_eq!(
        serde_json::from_str::<Value>(&request.body).unwrap(),
        canonical(&file)
    );
}

/// A workbook of the mixed fixture: items open on rows 2 (two meanings), 4 and 5.
fn mixed_workbook() -> PathBuf {
    let file: Value =
        serde_json::from_slice(&std::fs::read(fixture_path("valid/mixed.json")).unwrap()).unwrap();
    let path = temp_dir().join("mixed.xlsx");
    std::fs::write(&path, xlsx::write(&file).unwrap()).unwrap();
    path
}

#[test]
fn server_errors_on_a_workbook_are_shown_by_cell_and_exit_2() {
    let server = answering(
        422,
        json!({ "errors": [
            { "path": "source_lang", "message": "must be en, the source language of the pack" },
            { "path": "items[0].translation.meanings[1].definition", "message": "must not be blank" },
            { "path": "items[2].translation.meanings[0].examples", "message": "must have 2 examples" },
            { "path": "", "message": "whole file" }
        ], "more": 5 }),
    );
    let report = run_on(
        &server,
        &["import", mixed_workbook().to_str().unwrap(), "--dry-run"],
    );
    assert_eq!(report.code, 2);
    assert_eq!(report.stdout, None);
    assert_eq!(
        stderr(&report),
        "invalid import file: 9 errors\n  \
         pack!R3 (source_lang): must be en, the source language of the pack\n  \
         items!R3 (definition_translated): must not be blank\n  \
         items!R5 (examples_translated): must have 2 examples\n  \
         file: whole file\n  \
         … and 5 more"
    );
}

#[test]
fn server_errors_on_a_json_file_are_shown_by_path() {
    let server = answering(
        422,
        json!({ "errors": [{ "path": "items[0].ipa", "message": "is required for a word" }] }),
    );
    let path = fixture_path("valid/word.json");
    let report = run_on(&server, &["import", path.to_str().unwrap()]);
    assert_eq!(report.code, 2);
    assert_eq!(
        stderr(&report),
        "invalid import file: 1 error\n  items[0].ipa: is required for a word"
    );
}

#[test]
fn import_maps_404_413_and_auth_failures() {
    let path = mixed_workbook();
    let path = path.to_str().unwrap();
    let missing = run_on(
        &answering(404, json!({ "error": "pack not found" })),
        &["import", path],
    );
    assert_eq!(missing.code, 2);
    assert!(
        stderr(&missing).ends_with(
            "pack!R2 (pack): no pack has the slug english (create it with `os-widget pack create`)"
        ),
        "{missing:?}"
    );
    let large = run_on(
        &answering(413, json!({ "error": "file too large" })),
        &["import", path],
    );
    assert_eq!(large.code, 2);
    assert!(stderr(&large).contains("larger than the 5 MB"));
    let unauthorized = run_on(
        &answering(401, json!({ "error": "unauthorized" })),
        &["import", path],
    );
    assert_eq!(unauthorized.code, 1);
    assert_eq!(
        stderr(&unauthorized),
        "HTTP 401: unauthorized (check OS_WIDGET_PUBLISH_TOKEN)"
    );
    let forbidden = run_on(
        &answering(403, json!({ "error": "forbidden" })),
        &["import", path],
    );
    assert_eq!(forbidden.code, 1);
    assert!(stderr(&forbidden).contains("is not a publish token"));
    let upstream = run_on(
        &answering(502, json!({ "error": "upstream failure" })),
        &["import", path],
    );
    assert_eq!(
        (upstream.code, stderr(&upstream)),
        (1, "HTTP 502: upstream failure")
    );
}

#[test]
fn a_file_with_layout_errors_or_no_usable_slug_is_never_sent() {
    let dir = temp_dir();
    let mut cases = Vec::new();

    let not_json = dir.join("broken.json");
    std::fs::write(&not_json, "{ not json").unwrap();
    cases.push((not_json, "file: is not valid JSON"));

    let no_slug = dir.join("no-slug.json");
    std::fs::write(
        &no_slug,
        r#"{"format":"os-widget/pack-import@1","items":[]}"#,
    )
    .unwrap();
    cases.push((no_slug, "pack: is required"));

    let bad_slug = dir.join("bad-slug.json");
    std::fs::write(&bad_slug, r#"{"pack":"English Pack"}"#).unwrap();
    cases.push((bad_slug, "pack: `English Pack` is not a pack slug"));

    let not_xlsx = dir.join("fake.xlsx");
    std::fs::write(&not_xlsx, "plain text").unwrap();
    cases.push((not_xlsx, "file: is not a readable .xlsx workbook"));

    let server = answering(200, counts(true));
    for (path, error) in cases {
        let report = run_on(&server, &["import", path.to_str().unwrap()]);
        assert_eq!(report.code, 2, "{path:?}");
        assert!(stderr(&report).contains(error), "{path:?}: {report:?}");
    }
    assert!(server.requests().is_empty());

    let missing = run_offline(&["import", dir.join("absent.json").to_str().unwrap()]);
    assert_eq!(missing.code, 1);
    assert!(stderr(&missing).starts_with("cannot read"));
}
