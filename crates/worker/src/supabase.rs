//! PostgREST calls with the service role key, and the timestamps they need.

use serde::de::DeserializeOwned;
use worker::{
    Env, Error, Fetch, Headers, Method, Request, RequestInit, Result, js_sys, wasm_bindgen::JsValue,
};

/// Error message that marks a failed PostgREST call; the router answers it with 502.
pub const UPSTREAM_FAILURE: &str = "upstream error";

/// Calls `{SUPABASE_URL}/rest/v1/{path}` and decodes the returned rows.
///
/// A non-2xx answer is logged and turned into an error carrying
/// [`UPSTREAM_FAILURE`], so upstream details never reach the caller.
pub async fn rows<T: DeserializeOwned>(
    env: &Env,
    method: Method,
    path: &str,
    body: Option<String>,
    prefer: Option<&str>,
) -> Result<Vec<T>> {
    send(env, method, path, body, prefer).await?.json().await
}

/// Calls the Postgres function `name` through PostgREST and returns its result.
///
/// A function that returns a scalar or a JSON object answers with that value,
/// not with an array of rows, so this is not [`rows`]. Failures are handled as
/// in [`rows`].
pub async fn rpc<T: DeserializeOwned>(env: &Env, name: &str, args: String) -> Result<T> {
    send(env, Method::Post, &format!("rpc/{name}"), Some(args), None)
        .await?
        .json()
        .await
}

/// Calls the Postgres function `name` for its effect only; failures are handled
/// as in [`rows`]. Used for functions that return `void`, whose answer has no body.
pub async fn rpc_void(env: &Env, name: &str, args: String) -> Result<()> {
    send(env, Method::Post, &format!("rpc/{name}"), Some(args), None).await?;
    Ok(())
}

/// A user id checked to be a UUID, so it is safe inside a PostgREST filter.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct UserId(String);

impl UserId {
    /// `None` unless `s` is a hyphenated UUID.
    pub fn parse(s: &str) -> Option<Self> {
        crate::items::is_uuid(s).then(|| Self(s.to_ascii_lowercase()))
    }

    pub fn as_str(&self) -> &str {
        &self.0
    }
}

/// The only way to build a PostgREST path for a client's rows of `table`
/// (`items`, `events`): it always starts with the `user_id` filter, so no
/// client query can reach another user's rows. `query` holds the other
/// parameters, already encoded, and may be empty.
pub fn user_path(table: &str, user: &UserId, query: &str) -> String {
    let base = format!("{table}?user_id=eq.{}", user.0);
    if query.is_empty() {
        base
    } else {
        format!("{base}&{query}")
    }
}

/// A PostgREST answer kept whole, for callers that map its errors themselves.
pub struct Answer {
    pub status: u16,
    pub body: String,
}

impl Answer {
    pub fn is_success(&self) -> bool {
        (200..300).contains(&self.status)
    }

    /// The SQLSTATE or `PGRST…` code of an error answer, if its body has one.
    pub fn error_code(&self) -> Option<String> {
        #[derive(serde::Deserialize)]
        struct ErrorBody {
            code: Option<String>,
        }
        serde_json::from_str::<ErrorBody>(&self.body).ok()?.code
    }
}

/// Calls the Postgres function `name` and returns the answer whatever its status,
/// with the body left as text, so it can be passed on without being decoded.
///
/// `args` is any fetch body holding the JSON arguments, such as a string or a
/// `Blob` assembled around bytes that never entered Wasm.
pub async fn rpc_answer(env: &Env, name: &str, args: impl Into<JsValue>) -> Result<Answer> {
    let path = format!("rpc/{name}");
    let mut resp = request(env, Method::Post, &path, Some(args.into()), None).await?;
    let status = resp.status_code();
    let body = resp.text().await?;
    Ok(Answer { status, body })
}

async fn send(
    env: &Env,
    method: Method,
    path: &str,
    body: Option<String>,
    prefer: Option<&str>,
) -> Result<worker::Response> {
    let body = body.map(|b| JsValue::from_str(&b));
    let mut resp = request(env, method, path, body, prefer).await?;
    let status = resp.status_code();
    if !(200..300).contains(&status) {
        let text = resp.text().await.unwrap_or_default();
        worker::console_error!("supabase {status}: {text}");
        return Err(Error::RustError(UPSTREAM_FAILURE.into()));
    }
    Ok(resp)
}

async fn request(
    env: &Env,
    method: Method,
    path: &str,
    body: Option<JsValue>,
    prefer: Option<&str>,
) -> Result<worker::Response> {
    let base = env.var("SUPABASE_URL")?.to_string();
    let key = env.secret("SUPABASE_SERVICE_ROLE_KEY")?.to_string();

    let headers = Headers::new();
    headers.set("apikey", &key)?;
    headers.set("Authorization", &format!("Bearer {key}"))?;
    headers.set("Accept", "application/json")?;
    if body.is_some() {
        headers.set("Content-Type", "application/json")?;
    }
    if let Some(prefer) = prefer {
        headers.set("Prefer", prefer)?;
    }

    let mut init = RequestInit::new();
    init.with_method(method)
        .with_headers(headers)
        .with_body(body);
    let url = format!("{}/rest/v1/{path}", base.trim_end_matches('/'));
    Fetch::Request(Request::new_with_init(&url, &init)?)
        .send()
        .await
}

/// Percent-encodes a query value, keeping only RFC 3986 unreserved characters.
pub fn encode(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    for byte in value.bytes() {
        if byte.is_ascii_alphanumeric() || matches!(byte, b'-' | b'.' | b'_' | b'~') {
            out.push(char::from(byte));
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}

/// Current time in milliseconds since the epoch.
pub fn now_ms() -> f64 {
    js_sys::Date::now()
}

/// ISO 8601 timestamp for `ms` milliseconds since the epoch.
///
/// `ms` must be within the JS `Date` range: `toISOString` throws past it,
/// which would trap the Wasm.
pub fn iso(ms: f64) -> Result<String> {
    js_sys::Date::new(&JsValue::from_f64(ms))
        .to_iso_string()
        .as_string()
        .ok_or_else(|| Error::RustError("timestamp out of range".into()))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn answer(status: u16, body: &str) -> Answer {
        Answer {
            status,
            body: body.to_owned(),
        }
    }

    #[test]
    fn answer_reads_the_postgrest_error_code() {
        let raised =
            r#"{"code":"P0002","details":null,"hint":null,"message":"no pack has the slug x"}"#;
        assert_eq!(answer(400, raised).error_code().as_deref(), Some("P0002"));
        assert_eq!(answer(400, "not json").error_code(), None);
        assert_eq!(answer(200, "null").error_code(), None);
        assert!(answer(204, "").is_success());
        assert!(!answer(400, raised).is_success());
    }

    #[test]
    fn encode_keeps_unreserved_characters() {
        assert_eq!(encode("abc-XYZ_0.9~"), "abc-XYZ_0.9~");
    }

    #[test]
    fn encode_escapes_reserved_and_non_ascii() {
        assert_eq!(encode("a b&c=d,e"), "a%20b%26c%3Dd%2Ce");
        assert_eq!(
            encode("2026-11-23T02:00:00.000+00:00"),
            "2026-11-23T02%3A00%3A00.000%2B00%3A00"
        );
        assert_eq!(encode("(\"x\")"), "%28%22x%22%29");
        assert_eq!(encode("é"), "%C3%A9");
    }
}
