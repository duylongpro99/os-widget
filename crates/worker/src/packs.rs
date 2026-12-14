//! `/packs` endpoints: pack management and import, for the publish token only.
//!
//! The SQL functions `pack_list`, `pack_create`, `pack_info`, `pack_update` and
//! `pack_import` do the work and the validation. An import file is forwarded to
//! `pack_import` as it came, without being decoded here: a file of 2,000 items
//! would not fit the CPU budget of one invocation if the Worker parsed it. Its
//! bytes stay on the JavaScript side and are not even copied into Wasm.

use serde::Deserialize;
use serde_json::{Value, json};
use worker::wasm_bindgen::JsValue;
use worker::wasm_bindgen_futures::JsFuture;
use worker::{Env, Request, Response, Result, js_sys, web_sys};

use crate::supabase::{self, Answer};
use crate::{error, json_response};

/// Largest import body, in bytes.
pub const MAX_IMPORT_BYTES: u64 = 5 * 1024 * 1024;

/// Start of the message `pack_import` gives at path `pack` when no pack has the slug.
const UNKNOWN_PACK_MESSAGE: &str = "no pack has the slug ";

/// Whether `s` can be a pack slug: the check on `language_packs.slug`.
pub fn is_slug(s: &str) -> bool {
    let bytes = s.as_bytes();
    let allowed = |b: &u8| b.is_ascii_lowercase() || b.is_ascii_digit() || *b == b'-';
    (1..=63).contains(&bytes.len()) && bytes[0] != b'-' && bytes.iter().all(allowed)
}

/// The body of `POST /packs`.
#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
struct NewPack {
    slug: String,
    name: String,
    source_lang: String,
    #[serde(default)]
    target_langs: Vec<String>,
    #[serde(default)]
    sources: Option<Value>,
}

/// `GET /packs`: every pack with its counts, as `pack_list` returns it.
pub async fn list(env: &Env) -> Result<Response> {
    let answer = supabase::rpc_answer(env, "pack_list", "{}".to_owned()).await?;
    if answer.is_success() {
        return raw_json(200, answer.body);
    }
    management_error(&answer)
}

/// `POST /packs`: creates a draft pack. 201 with the pack, 409 when the slug is
/// taken, 400 when the body or a value is refused.
pub async fn create(mut req: Request, env: &Env) -> Result<Response> {
    let bytes = req.bytes().await?;
    let pack: NewPack = match serde_json::from_slice(&bytes) {
        Ok(pack) => pack,
        Err(e) => return invalid_pack(&e.to_string()),
    };
    let args = json!({
        "p_slug": pack.slug,
        "p_name": pack.name,
        "p_source_lang": pack.source_lang,
        "p_target_langs": pack.target_langs,
        "p_sources": pack.sources,
    });
    let answer = supabase::rpc_answer(env, "pack_create", args.to_string()).await?;
    if answer.is_success() {
        return raw_json(201, answer.body);
    }
    management_error(&answer)
}

/// `GET /packs/{slug}`: the pack with its counts and sources, or 404.
pub async fn info(env: &Env, slug: &str) -> Result<Response> {
    let args = json!({ "p_slug": slug }).to_string();
    let answer = supabase::rpc_answer(env, "pack_info", args).await?;
    if !answer.is_success() {
        return management_error(&answer);
    }
    // `pack_info` returns SQL null for an unknown slug, which PostgREST sends as `null`.
    if answer.body.trim() == "null" {
        return error(404, "pack not found");
    }
    raw_json(200, answer.body)
}

/// `PATCH /packs/{slug}`: changes `name`, `target_langs`, `status` or `sources`.
/// 200 with the pack, 404 for an unknown slug, 400 for a refused patch.
pub async fn update(mut req: Request, env: &Env, slug: &str) -> Result<Response> {
    let bytes = req.bytes().await?;
    let Ok(patch) = serde_json::from_slice::<Value>(&bytes) else {
        return error(400, "invalid json");
    };
    let args = json!({ "p_slug": slug, "p_patch": patch }).to_string();
    let answer = supabase::rpc_answer(env, "pack_update", args).await?;
    if answer.is_success() {
        return raw_json(200, answer.body);
    }
    management_error(&answer)
}

/// `POST /packs/{slug}/import?dry_run=true|false`: forwards the file to
/// `pack_import`. 200 with the counts, 422 with every error, 404 for an unknown
/// pack, 413 for a body over [`MAX_IMPORT_BYTES`], 400 for a body that is not JSON.
pub async fn import(req: Request, env: &Env, slug: &str) -> Result<Response> {
    let url = req.url()?;
    let Some(dry_run) = dry_run(
        url.query_pairs()
            .filter(|(k, _)| k == "dry_run")
            .map(|(_, v)| v),
    ) else {
        return error(400, "invalid dry_run");
    };
    // Refused before the body is read, so a large upload costs no CPU here.
    if declared_too_large(req.headers().get("Content-Length")?.as_deref()) {
        return error(413, "file too large");
    }
    let file = js_sys::ArrayBuffer::from(JsFuture::from(req.inner().array_buffer()?).await?);
    if u64::from(file.byte_length()) > MAX_IMPORT_BYTES {
        return error(413, "file too large");
    }

    let (head, tail) = import_args_around(slug, dry_run);
    let parts = js_sys::Array::of3(&JsValue::from_str(head), &file, &JsValue::from_str(&tail));
    let args = web_sys::Blob::new_with_buffer_source_sequence(&parts)?;
    let answer = supabase::rpc_answer(env, "pack_import", args).await?;
    if !answer.is_success() {
        return match answer.error_code().as_deref() {
            // PostgREST refuses a body that is not JSON before calling the function.
            Some("PGRST102" | "22P02" | "22P05") => error(400, "invalid json"),
            _ => upstream_failure(&answer),
        };
    }
    let Ok(result) = serde_json::from_str::<Value>(&answer.body) else {
        return upstream_failure(&answer);
    };
    match import_outcome(&result) {
        ImportOutcome::Done => raw_json(200, answer.body),
        ImportOutcome::UnknownPack => error(404, "pack not found"),
        ImportOutcome::Invalid => raw_json(422, answer.body),
    }
}

/// Reads the `dry_run` query values: exactly one, `true` or `false`.
fn dry_run<I, S>(mut values: I) -> Option<bool>
where
    I: Iterator<Item = S>,
    S: AsRef<str>,
{
    let value = match values.next()?.as_ref() {
        "true" => true,
        "false" => false,
        _ => return None,
    };
    values.next().is_none().then_some(value)
}

/// Whether a `Content-Length` header announces more than [`MAX_IMPORT_BYTES`].
/// A missing or unreadable header is checked after reading, on the body itself.
fn declared_too_large(content_length: Option<&str>) -> bool {
    content_length
        .and_then(|v| v.trim().parse::<u64>().ok())
        .is_some_and(|n| n > MAX_IMPORT_BYTES)
}

/// The JSON text that goes before and after the raw file to make the arguments
/// of `pack_import`, so the file is never decoded in the Worker.
///
/// The file comes first: if a malformed body smuggles in `p_slug` or
/// `p_dry_run` keys, the ones written after it are the ones that count.
fn import_args_around(slug: &str, dry_run: bool) -> (&'static str, String) {
    let slug = Value::String(slug.to_owned());
    (
        "{\"p_file\":",
        format!(",\"p_slug\":{slug},\"p_dry_run\":{dry_run}}}"),
    )
}

#[derive(Debug, PartialEq, Eq)]
enum ImportOutcome {
    Done,
    UnknownPack,
    Invalid,
}

/// Classifies the answer of `pack_import`. An unknown pack is not raised: it is
/// one error at path `pack` whose message starts with [`UNKNOWN_PACK_MESSAGE`].
/// It means 404 only when it is the only error; with others the file is 422.
fn import_outcome(result: &Value) -> ImportOutcome {
    let Some(errors) = result.get("errors") else {
        return ImportOutcome::Done;
    };
    match errors.as_array().map(Vec::as_slice) {
        Some([only])
            if result.get("more").is_none()
                && only.get("path").and_then(Value::as_str) == Some("pack")
                && only
                    .get("message")
                    .and_then(Value::as_str)
                    .is_some_and(|m| m.starts_with(UNKNOWN_PACK_MESSAGE)) =>
        {
            ImportOutcome::UnknownPack
        }
        _ => ImportOutcome::Invalid,
    }
}

/// Maps a failed `pack_create`, `pack_update`, `pack_info` or `pack_list` call:
/// the SQL errors the functions raise on purpose become 4xx, anything else 502.
fn management_error(answer: &Answer) -> Result<Response> {
    match answer.error_code().as_deref() {
        Some("P0002") => error(404, "pack not found"),
        Some("23505") => error(409, "pack exists"),
        Some("22023" | "23514") => invalid_pack(&error_message(answer)),
        _ => upstream_failure(answer),
    }
}

fn error_message(answer: &Answer) -> String {
    serde_json::from_str::<Value>(&answer.body)
        .ok()
        .and_then(|v| v.get("message").and_then(Value::as_str).map(str::to_owned))
        .unwrap_or_default()
}

fn invalid_pack(message: &str) -> Result<Response> {
    json_response(400, &json!({ "error": "invalid pack", "message": message }))
}

/// Logs the status and code only: an error body can quote the imported file.
fn upstream_failure(answer: &Answer) -> Result<Response> {
    let code = answer.error_code().unwrap_or_default();
    worker::console_error!("supabase {} {code}", answer.status);
    error(502, supabase::UPSTREAM_FAILURE)
}

/// A JSON response whose body is already JSON text, passed on without decoding.
pub(crate) fn raw_json(status: u16, body: String) -> Result<Response> {
    let resp = Response::ok(body)?.with_status(status);
    resp.headers().set("Content-Type", "application/json")?;
    Ok(resp)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn import_args(slug: &str, dry_run: bool, file: &str) -> String {
        let (head, tail) = import_args_around(slug, dry_run);
        format!("{head}{file}{tail}")
    }

    #[test]
    fn slugs_follow_the_table_check() {
        for slug in ["english", "a", "0-x", "a-b-c", &"a".repeat(63)] {
            assert!(is_slug(slug), "{slug}");
        }
        for slug in [
            "",
            "-a",
            "A",
            "a_b",
            "a.b",
            "a b",
            "é",
            "a/b",
            &"a".repeat(64),
        ] {
            assert!(!is_slug(slug), "{slug}");
        }
    }

    #[test]
    fn import_args_wrap_the_raw_file() {
        let file = r#"{"items":[{"text":"}{","gloss":"phá vỡ sự ngại ngùng 🧊"}]}"#;
        let args = import_args("english", true, file);
        assert_eq!(
            args,
            format!(r#"{{"p_file":{file},"p_slug":"english","p_dry_run":true}}"#)
        );
        let value: Value = serde_json::from_str(&args).unwrap();
        assert_eq!(
            value["p_file"],
            serde_json::from_str::<Value>(file).unwrap()
        );
        assert_eq!(value["p_slug"], "english");
        assert_eq!(value["p_dry_run"], true);
        assert_eq!(
            import_args("x", false, "{}"),
            r#"{"p_file":{},"p_slug":"x","p_dry_run":false}"#
        );
    }

    #[test]
    fn import_args_put_the_given_slug_and_mode_last() {
        // serde_json, like Postgres json_to_record, keeps the last of duplicate keys.
        let smuggled = r#"{}, "p_slug": "other", "p_dry_run": false"#;
        let value: Value = serde_json::from_str(&import_args("english", true, smuggled)).unwrap();
        assert_eq!(value["p_slug"], "english");
        assert_eq!(value["p_dry_run"], true);

        // A key spelled with an escape decodes to the same name and still comes first.
        let escaped = r#"{}, "p_slug": "other", "p_dry_run": false"#;
        let value: Value = serde_json::from_str(&import_args("english", true, escaped)).unwrap();
        assert_eq!(value["p_slug"], "english");
        assert_eq!(value["p_dry_run"], true);
    }

    #[test]
    fn a_file_cannot_swallow_the_given_slug_and_mode() {
        // A file that leaves a string, object or array open, or ends in an escape,
        // tries to pull the Worker's keys inside its own value: the whole body is
        // then not JSON, and PostgREST refuses it before calling the function.
        for file in [
            r#""open"#,
            r#""open\"#,
            r#"{"a": "#,
            r#"{}, "p_slug": "other", "x": {"a": 1"#,
            r#"[1"#,
        ] {
            let args = import_args("english", true, file);
            assert!(serde_json::from_str::<Value>(&args).is_err(), "{args}");
        }
    }

    #[test]
    fn dry_run_needs_exactly_one_true_or_false() {
        assert_eq!(dry_run(["true"].into_iter()), Some(true));
        assert_eq!(dry_run(["false"].into_iter()), Some(false));
        assert_eq!(dry_run(std::iter::empty::<&str>()), None);
        for bad in ["", "1", "yes", "TRUE"] {
            assert_eq!(dry_run([bad].into_iter()), None, "{bad}");
        }
        assert_eq!(dry_run(["true", "false"].into_iter()), None);
    }

    #[test]
    fn bodies_over_five_megabytes_are_refused_by_header() {
        assert!(!declared_too_large(None));
        assert!(!declared_too_large(Some("0")));
        assert!(!declared_too_large(Some("5242880")));
        assert!(declared_too_large(Some("5242881")));
        assert!(declared_too_large(Some(" 104857600 ")));
        assert!(!declared_too_large(Some("abc")));
    }

    #[test]
    fn counts_mean_done() {
        let result = json!({ "added": 2, "updated": 0, "unchanged": 0, "other_langs_reset": 0, "dry_run": true });
        assert_eq!(import_outcome(&result), ImportOutcome::Done);
    }

    #[test]
    fn an_unknown_pack_alone_is_404() {
        let result =
            json!({ "errors": [{ "path": "pack", "message": "no pack has the slug nope" }] });
        assert_eq!(import_outcome(&result), ImportOutcome::UnknownPack);
    }

    #[test]
    fn an_unknown_pack_with_other_errors_is_422() {
        let result = json!({ "errors": [
            { "path": "pack", "message": "no pack has the slug nope" },
            { "path": "items[0].text", "message": "must not be blank" },
        ] });
        assert_eq!(import_outcome(&result), ImportOutcome::Invalid);
        let capped = json!({ "errors": [{ "path": "pack", "message": "no pack has the slug nope" }], "more": 3 });
        assert_eq!(import_outcome(&capped), ImportOutcome::Invalid);
    }

    #[test]
    fn other_pack_errors_are_422() {
        for message in [
            "must be english, the pack being imported into",
            "is required and must be a string",
        ] {
            let result = json!({ "errors": [{ "path": "pack", "message": message }] });
            assert_eq!(import_outcome(&result), ImportOutcome::Invalid, "{message}");
        }
        let result =
            json!({ "errors": [{ "path": "items[0]", "message": "no pack has the slug x" }] });
        assert_eq!(import_outcome(&result), ImportOutcome::Invalid);
    }
}
