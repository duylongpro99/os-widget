//! Mac accounts: registering a Mac to a gmail account, the account a device
//! belongs to, web sign-in codes, unlinking a Mac, and marking a card's word known.

use serde::Deserialize;
use serde_json::{Value, json};
use worker::{Env, Method, Request, Response, Result};

use crate::auth;
use crate::supabase::{self, UserId, encode};
use crate::{error, json_response, no_content, read_json};

/// Longest device name accepted, in characters.
const MAX_DEVICE_NAME_CHARS: usize = 100;

/// Longest email accepted, in bytes (RFC 5321 path limit).
const MAX_EMAIL_LEN: usize = 254;

#[derive(Deserialize)]
struct Registration {
    email: String,
    device_name: String,
    #[serde(default)]
    code: Option<String>,
}

#[derive(Deserialize)]
struct IdRow {
    id: String,
}

#[derive(Deserialize)]
struct AccountRow {
    email: Option<String>,
    signal_topic: String,
    timezone: String,
}

#[derive(Deserialize)]
struct TimezonePatch {
    timezone: String,
}

/// `POST /account/register`: registers this Mac as a device of the account of
/// `email`, creating the account when the email is new. A known email needs a
/// sign-in code from one of that account's Macs; an account with no Mac left
/// takes the new Mac without one.
///
/// 201 `{device_token, email, signal_topic, supabase_url, supabase_publishable_key}`;
/// 400 `invalid_email`, 409 `email_taken`, 400 `invalid_code`.
pub async fn register(mut req: Request, env: &Env) -> Result<Response> {
    let Some(body) = read_json::<Registration>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    let Some(email) = normalize_email(&body.email) else {
        return error(400, "invalid_email");
    };
    let Some(name) = device_name(&body.device_name) else {
        return error(400, "invalid_device_name");
    };
    let code_hash = match body.code.as_deref() {
        None => None,
        Some(code) if !auth::is_code(code) => return error(400, "invalid_code"),
        // A code for an email nobody has yet is ignored: the account is created.
        Some(code) => user_id_by_email(env, &email)
            .await?
            .map(|user| auth::code_hash(user.as_str(), code)),
    };

    let token = auth::new_token(auth::random_fill)?;
    let args = json!({
        "p_email": email,
        "p_name": name,
        "p_token_hash": auth::sha256_hex(token.as_bytes()),
        "p_code_hash": code_hash,
    });
    let result: Value = supabase::rpc(env, "account_register", args.to_string()).await?;
    match result.get("error").and_then(Value::as_str) {
        Some("email_taken") => return error(409, "email_taken"),
        Some("invalid_code") => return error(400, "invalid_code"),
        Some(other) => return Err(format!("account_register answered {other}").into()),
        None => {}
    }
    let topic = result
        .get("signal_topic")
        .and_then(Value::as_str)
        .ok_or("account_register returned no signal_topic")?;

    let (supabase_url, supabase_publishable_key) = supabase_config(env)?;
    json_response(
        201,
        &json!({
            "device_token": token,
            "email": email,
            "signal_topic": topic,
            "supabase_url": supabase_url,
            "supabase_publishable_key": supabase_publishable_key,
        }),
    )
}

/// `GET /me`: the device's account, its timezone and where its Realtime signal
/// comes from.
pub async fn me(env: &Env, user: &UserId) -> Result<Response> {
    let rows: Vec<AccountRow> = supabase::rows(
        env,
        Method::Get,
        &format!("users?id=eq.{}&select=email,signal_topic,timezone", user.as_str()),
        None,
        None,
    )
    .await?;
    let account = rows.into_iter().next().ok_or("the device's user is gone")?;
    let (supabase_url, supabase_publishable_key) = supabase_config(env)?;
    json_response(
        200,
        &json!({
            "email": account.email,
            "signal_topic": account.signal_topic,
            "timezone": account.timezone,
            "supabase_url": supabase_url,
            "supabase_publishable_key": supabase_publishable_key,
        }),
    )
}

/// `PATCH /me`: body `{timezone}`, the Mac's IANA timezone, which sets the
/// account's local day for sending. Answers as `GET /me`; 400
/// `invalid_settings` for an unknown timezone.
pub async fn update_timezone(mut req: Request, env: &Env, user: &UserId) -> Result<Response> {
    let Some(patch) = read_json::<TimezonePatch>(&mut req).await? else {
        return error(400, "invalid_body");
    };
    let args = json!({ "p_user": user.as_str(), "p_patch": { "timezone": patch.timezone } });
    let answer = supabase::rpc_answer(env, "user_update_settings", args.to_string()).await?;
    if !answer.is_success() {
        return match answer.error_code().as_deref() {
            Some("22023") => crate::web::refused(&answer, "invalid_settings"),
            _ => crate::web::upstream_failure(&answer),
        };
    }
    me(env, user).await
}

/// `POST /me/login-code`: a new 6-digit code for web sign-in or for linking
/// another Mac, valid five minutes. It replaces the account's previous code.
pub async fn login_code(env: &Env, user: &UserId) -> Result<Response> {
    let code = auth::new_code(auth::random_fill)?;
    let expires_at = supabase::iso(supabase::now_ms() + (auth::LOGIN_CODE_TTL_SECS * 1000) as f64)?;
    let args = json!({
        "p_user": user.as_str(),
        "p_code_hash": auth::code_hash(user.as_str(), &code),
        "p_expires_at": expires_at,
    });
    supabase::rpc_void(env, "login_code_issue", args.to_string()).await?;
    json_response(200, &json!({ "code": code, "expires_at": expires_at }))
}

/// `DELETE /me/device`: unlinks the calling Mac; its token stops working.
pub async fn delete_device(env: &Env, token_hash: &str) -> Result<Response> {
    let args = json!({ "p_token_hash": token_hash });
    supabase::rpc_void(env, "device_delete", args.to_string()).await?;
    no_content()
}

/// `POST /items/{id}/known`: marks known the word of one of the caller's vocab
/// cards. 404 when the item is not the caller's vocab card.
pub async fn mark_item_known(env: &Env, user: &UserId, id: &str) -> Result<Response> {
    let args = json!({ "p_user": user.as_str(), "p_item_id": id });
    if supabase::rpc::<bool>(env, "item_mark_known", args.to_string()).await? {
        no_content()
    } else {
        error(404, "not_found")
    }
}

/// The id of the user with this (normalized) email, if any.
pub async fn user_id_by_email(env: &Env, email: &str) -> Result<Option<UserId>> {
    let rows: Vec<IdRow> = supabase::rows(
        env,
        Method::Get,
        &format!("users?email=eq.{}&select=id", encode(email)),
        None,
        None,
    )
    .await?;
    Ok(rows.first().and_then(|row| UserId::parse(&row.id)))
}

/// The Supabase URL and publishable key the Mac uses for its Realtime signal.
fn supabase_config(env: &Env) -> Result<(String, String)> {
    Ok((
        env.var("SUPABASE_URL")?.to_string(),
        env.var("SUPABASE_PUBLISHABLE_KEY")?.to_string(),
    ))
}

/// Trims and lower-cases `raw`; `Some` only for a gmail address, that is
/// `^[a-z0-9._%+-]+@gmail\.com$`.
pub fn normalize_email(raw: &str) -> Option<String> {
    let email = raw.trim().to_lowercase();
    let local = email.strip_suffix("@gmail.com")?;
    let allowed = |b: u8| b.is_ascii_lowercase() || b.is_ascii_digit() || b"._%+-".contains(&b);
    (email.len() <= MAX_EMAIL_LEN && !local.is_empty() && local.bytes().all(allowed))
        .then_some(email)
}

/// The trimmed device name, when it is 1 to 100 characters without control characters.
fn device_name(raw: &str) -> Option<&str> {
    let name = raw.trim();
    let chars = name.chars().count();
    ((1..=MAX_DEVICE_NAME_CHARS).contains(&chars) && !name.chars().any(char::is_control))
        .then_some(name)
}
