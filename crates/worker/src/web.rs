//! `/api/` endpoints for the web marketplace: sign-in by email and a code from
//! the Mac, the session user's settings, the store, the library, words, and the
//! admin pages.
//!
//! The SQL functions do the work and the validation; handlers map their answers.

use serde::{Deserialize, Serialize};
use serde_json::{Map, Value, json};
use worker::{Env, Error, Method, Request, Response, Result};

use crate::account::{normalize_email, user_id_by_email};
use crate::auth;
use crate::packs::raw_json;
use crate::supabase::{self, Answer, UserId};
use crate::{error, json_response, no_content, read_json};

/// What `GET /api/me` shows of the session user.
#[derive(Debug, Deserialize, Serialize)]
pub struct Me {
    email: Option<String>,
    is_admin: bool,
    vocab_enabled: bool,
    interval_minutes: i64,
    timezone: String,
}

/// The signed-in web user, loaded from the `users` row.
pub struct WebUser {
    pub me: Me,
}

impl WebUser {
    /// Loads the user's row; `is_admin` is the row's `is_owner`.
    pub async fn load(env: &Env, id: &UserId) -> Result<Self> {
        let rows: Vec<Me> = supabase::rows(
            env,
            Method::Get,
            &format!(
                "users?id=eq.{}&select=email,is_admin:is_owner,vocab_enabled,interval_minutes,timezone",
                id.as_str()
            ),
            None,
            None,
        )
        .await?;
        let me = rows
            .into_iter()
            .next()
            .ok_or("the session's user is gone")?;
        Ok(Self { me })
    }
}

/// `Some(403 forbidden)` unless the user is the admin (the owner).
pub fn require_admin(user: &WebUser) -> Option<Result<Response>> {
    (!user.me.is_admin).then(|| error(403, "forbidden"))
}

/// Whether a request to `path` with `method` must carry `Origin: WEB_ORIGIN`:
/// every write under `/api/`.
pub fn needs_origin(method: &Method, path: &str) -> bool {
    path.starts_with("/api/")
        && matches!(
            method,
            Method::Post | Method::Put | Method::Patch | Method::Delete
        )
}

/// Whether the `Origin` header is the web app's. An empty `WEB_ORIGIN` never matches.
pub fn origin_allowed(origin: Option<&str>, web_origin: &str) -> bool {
    !web_origin.is_empty() && origin == Some(web_origin)
}

#[derive(Deserialize)]
struct Login {
    email: String,
    code: String,
}

/// `POST /api/login`: exchanges an email and a code shown on the Mac for a
/// session cookie. Every failure (unknown email, wrong, expired or used-up
/// code) is the same 400 `invalid_code`.
pub async fn login(mut req: Request, env: &Env) -> Result<Response> {
    let Some(body) = read_json::<Login>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    let (Some(email), true) = (normalize_email(&body.email), auth::is_code(&body.code)) else {
        return error(400, "invalid_code");
    };
    let Some(candidate) = user_id_by_email(env, &email).await? else {
        return error(400, "invalid_code");
    };
    let args = json!({
        "p_email": email,
        "p_code_hash": auth::code_hash(candidate.as_str(), &body.code),
    });
    let checked: Option<String> = supabase::rpc(env, "login_code_check", args.to_string()).await?;
    let Some(user) = checked.as_deref().and_then(UserId::parse) else {
        return error(400, "invalid_code");
    };

    let token = auth::new_token(auth::random_fill)?;
    let expires_at =
        supabase::iso(supabase::now_ms() + (auth::SESSION_MAX_AGE_SECS * 1000) as f64)?;
    let args = json!({
        "p_user": user.as_str(),
        "p_token_hash": auth::sha256_hex(token.as_bytes()),
        "p_expires_at": expires_at,
    });
    supabase::rpc_void(env, "web_session_start", args.to_string()).await?;

    let resp = no_content()?;
    resp.headers()
        .set("Set-Cookie", &auth::session_set_cookie(&token))?;
    Ok(resp)
}

/// `POST /api/logout`: ends the session and clears the cookie.
pub async fn logout(env: &Env, token_hash: &str) -> Result<Response> {
    let args = json!({ "p_token_hash": token_hash });
    supabase::rpc_void(env, "web_session_end", args.to_string()).await?;
    let resp = no_content()?;
    resp.headers()
        .set("Set-Cookie", &auth::session_clear_cookie())?;
    Ok(resp)
}

/// `GET /api/me`: `{email, is_admin, vocab_enabled, interval_minutes, timezone}`.
pub async fn me(env: &Env, user: &UserId) -> Result<Response> {
    json_response(200, &WebUser::load(env, user).await?.me)
}

/// `PATCH /api/me`: changes `vocab_enabled`, `interval_minutes` or `timezone`
/// and answers with the new state. 400 `invalid_settings` for a refused patch.
pub async fn update_me(mut req: Request, env: &Env, user: &UserId) -> Result<Response> {
    let Some(patch) = read_json::<Value>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    let args = json!({ "p_user": user.as_str(), "p_patch": patch });
    let answer = supabase::rpc_answer(env, "user_update_settings", args.to_string()).await?;
    if !answer.is_success() {
        return match answer.error_code().as_deref() {
            Some("22023") => refused(&answer, "invalid_settings"),
            _ => upstream_failure(&answer),
        };
    }
    me(env, user).await
}

/// `GET /api/store`: every published pack, with whether the user owns it.
pub async fn store(env: &Env, user: &UserId) -> Result<Response> {
    let args = json!({ "p_user": user.as_str() });
    passthrough(supabase::rpc_answer(env, "store_list", args.to_string()).await?)
}

/// `GET /api/store/{slug}`: one published pack with samples; 404 when there is none.
pub async fn store_pack(env: &Env, user: &UserId, slug: &str) -> Result<Response> {
    let args = json!({ "p_user": user.as_str(), "p_slug": slug });
    let answer = supabase::rpc_answer(env, "store_pack", args.to_string()).await?;
    if answer.is_success() && answer.body.trim() == "null" {
        return error(404, "not_found");
    }
    passthrough(answer)
}

/// `POST /api/library/{pack_id}`: adds a free published pack to the library.
/// 204; 404 `not_found`; 402 `not_for_sale` for a priced pack.
pub async fn acquire_pack(env: &Env, user: &UserId, pack_id: &str) -> Result<Response> {
    let args = json!({ "p_user": user.as_str(), "p_pack": pack_id });
    let result: String = supabase::rpc(env, "user_acquire_pack", args.to_string()).await?;
    match result.as_str() {
        "ok" => no_content(),
        "not_found" => error(404, "not_found"),
        "not_for_sale" => error(402, "not_for_sale"),
        other => Err(format!("user_acquire_pack answered {other}").into()),
    }
}

#[derive(Deserialize)]
struct PackSwitch {
    enabled: bool,
}

/// `PUT /api/library/{pack_id}` with `{enabled}`: turns an owned pack on or off.
/// 204; 404 `not_found` when the user does not own it.
pub async fn set_pack(
    mut req: Request,
    env: &Env,
    user: &UserId,
    pack_id: &str,
) -> Result<Response> {
    let Some(body) = read_json::<PackSwitch>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    let args = json!({ "p_user": user.as_str(), "p_pack": pack_id, "p_enabled": body.enabled });
    let answer = supabase::rpc_answer(env, "user_set_pack", args.to_string()).await?;
    effect(&answer, "not_found")
}

/// `GET /api/words?filter=recent|known`: the user's recent or known words.
pub async fn words(req: Request, env: &Env, user: &UserId) -> Result<Response> {
    let url = req.url()?;
    let mut filters = url
        .query_pairs()
        .filter(|(k, _)| k == "filter")
        .map(|(_, v)| v);
    let filter = match (filters.next(), filters.next()) {
        (Some(f), None) if f == "recent" || f == "known" => f.into_owned(),
        _ => return error(400, "invalid_filter"),
    };
    let args = json!({ "p_user": user.as_str(), "p_filter": filter });
    passthrough(supabase::rpc_answer(env, "user_words", args.to_string()).await?)
}

#[derive(Deserialize)]
struct KnownWord {
    pack_id: String,
    word: String,
}

/// `POST /api/known` with `{pack_id, word}`: marks a word known. 204; 404
/// `not_found` when the pack has no such word.
pub async fn mark_known(mut req: Request, env: &Env, user: &UserId) -> Result<Response> {
    let Some(body) = read_json::<KnownWord>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    if !crate::items::is_uuid(&body.pack_id) {
        return error(404, "not_found");
    }
    set_known(env, user, &body.pack_id, &body.word, true).await
}

/// `DELETE /api/known/{pack_id}/{word}`: marks a word unknown again. `word` is
/// the percent-encoded path segment. 204; 404 `not_found` when the pack has no
/// such word.
pub async fn unmark_known(env: &Env, user: &UserId, pack_id: &str, word: &str) -> Result<Response> {
    let Some(word) = percent_decode(word) else {
        return error(404, "not_found");
    };
    set_known(env, user, pack_id, &word, false).await
}

async fn set_known(
    env: &Env,
    user: &UserId,
    pack_id: &str,
    word: &str,
    known: bool,
) -> Result<Response> {
    let args =
        json!({ "p_user": user.as_str(), "p_pack": pack_id, "p_word": word, "p_known": known });
    let answer = supabase::rpc_answer(env, "user_mark_known", args.to_string()).await?;
    effect(&answer, "not_found")
}

/// `GET /api/admin/users`: every user with device and pack counts.
pub async fn admin_users(env: &Env, user: &UserId) -> Result<Response> {
    if let Some(denied) = require_admin(&WebUser::load(env, user).await?) {
        return denied;
    }
    passthrough(supabase::rpc_answer(env, "admin_users", "{}".to_owned()).await?)
}

#[derive(Deserialize)]
struct PackListing {
    slug: String,
    description: String,
    price_vnd: i64,
}

/// `GET /api/admin/packs`: every pack as `pack_list` gives it (with
/// `pack_counts`), plus its `description` and `price_vnd`.
pub async fn admin_packs(env: &Env, user: &UserId) -> Result<Response> {
    if let Some(denied) = require_admin(&WebUser::load(env, user).await?) {
        return denied;
    }
    let mut packs: Vec<Map<String, Value>> =
        supabase::rpc(env, "pack_list", "{}".to_owned()).await?;
    let listings: Vec<PackListing> = supabase::rows(
        env,
        Method::Get,
        "language_packs?select=slug,description,price_vnd",
        None,
        None,
    )
    .await?;
    for pack in &mut packs {
        let slug = pack.get("slug").and_then(Value::as_str);
        if let Some(listing) = listings.iter().find(|l| Some(l.slug.as_str()) == slug) {
            pack.insert("description".into(), json!(listing.description));
            pack.insert("price_vnd".into(), json!(listing.price_vnd));
        }
    }
    json_response(200, &packs)
}

/// Keys the admin page may change on a pack.
const ADMIN_PACK_KEYS: [&str; 2] = ["description", "price_vnd"];

/// `PATCH /api/admin/packs/{slug}`: changes only `description` and `price_vnd`,
/// through `pack_update`. 200 with the pack; 404 `not_found`; 400 `invalid_patch`.
pub async fn admin_update_pack(
    mut req: Request,
    env: &Env,
    user: &UserId,
    slug: &str,
) -> Result<Response> {
    if let Some(denied) = require_admin(&WebUser::load(env, user).await?) {
        return denied;
    }
    let Some(patch) = read_json::<Map<String, Value>>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    if patch.keys().any(|k| !ADMIN_PACK_KEYS.contains(&k.as_str())) {
        return error(400, "invalid_patch");
    }
    let args = json!({ "p_slug": slug, "p_patch": patch });
    let answer = supabase::rpc_answer(env, "pack_update", args.to_string()).await?;
    if answer.is_success() {
        return raw_json(200, answer.body);
    }
    match answer.error_code().as_deref() {
        Some("P0002") => error(404, "not_found"),
        Some("22023" | "23514") => refused(&answer, "invalid_patch"),
        _ => upstream_failure(&answer),
    }
}

/// Answers 204 for a successful call made for its effect; a `22023` refusal
/// becomes 404 with `refused_code`.
fn effect(answer: &Answer, refused_code: &str) -> Result<Response> {
    if answer.is_success() {
        return no_content();
    }
    match answer.error_code().as_deref() {
        Some("22023") => error(404, refused_code),
        _ => upstream_failure(answer),
    }
}

/// Passes a successful JSON answer on as 200 without decoding it.
fn passthrough(answer: Answer) -> Result<Response> {
    if answer.is_success() {
        raw_json(200, answer.body)
    } else {
        upstream_failure(&answer)
    }
}

/// 400 with `code` and the database's message for a refused value.
pub(crate) fn refused(answer: &Answer, code: &str) -> Result<Response> {
    let message = serde_json::from_str::<Value>(&answer.body)
        .ok()
        .and_then(|v| v.get("message").and_then(Value::as_str).map(str::to_owned))
        .unwrap_or_default();
    json_response(400, &json!({ "error": code, "message": message }))
}

/// Logs the status and code only, and lets the router answer 502.
pub(crate) fn upstream_failure(answer: &Answer) -> Result<Response> {
    let code = answer.error_code().unwrap_or_default();
    worker::console_error!("supabase {} {code}", answer.status);
    Err(Error::RustError(supabase::UPSTREAM_FAILURE.into()))
}

/// Decodes `%XX` escapes of a path segment into UTF-8; `None` for a bad escape
/// or bytes that are not UTF-8.
fn percent_decode(segment: &str) -> Option<String> {
    let mut out = Vec::with_capacity(segment.len());
    let mut bytes = segment.bytes();
    while let Some(b) = bytes.next() {
        if b == b'%' {
            let hex = [bytes.next()?, bytes.next()?];
            if !hex.iter().all(u8::is_ascii_hexdigit) {
                return None;
            }
            out.push(u8::from_str_radix(std::str::from_utf8(&hex).ok()?, 16).ok()?);
        } else {
            out.push(b);
        }
    }
    String::from_utf8(out).ok()
}
