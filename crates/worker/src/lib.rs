//! HTTP API of os-widget: stores published envelopes in Supabase through PostgREST,
//! serves each user's items and ordered event log, registers Macs to accounts,
//! serves the web marketplace API under `/api/`, and manages and imports
//! language packs. The web app's static files are served by the assets binding
//! for every path the Worker does not own (see `run_worker_first` in
//! `wrangler.toml`).
//!
//! Every response body is JSON; errors are `{"error": "<code>"}`.

mod account;
mod auth;
mod events;
mod items;
mod packs;
mod supabase;
mod vocab;
mod web;

use auth::{Bearer, Credential};
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::json;
use supabase::UserId;
use worker::{
    Env, Error, Method, Request, Response, Result, ScheduleContext, ScheduledEvent, event,
};

#[event(fetch)]
async fn fetch(req: Request, env: Env, _ctx: worker::Context) -> Result<Response> {
    match handle(req, &env).await {
        Ok(resp) => Ok(resp),
        Err(Error::RustError(msg)) if msg == supabase::UPSTREAM_FAILURE => error(502, &msg),
        Err(e) => {
            worker::console_error!("{e}");
            error(500, "internal error")
        }
    }
}

/// Cron Trigger: asks the database to send the next vocabulary word to every user who is due.
#[event(scheduled)]
async fn scheduled(_event: ScheduledEvent, env: Env, _ctx: ScheduleContext) {
    vocab::tick(&env).await;
}

/// Who is calling, once their credential has been checked.
enum Caller {
    Publish,
    Device { user: UserId, token_hash: String },
    Session { user: UserId, token_hash: String },
}

impl Caller {
    fn credential(&self) -> Credential {
        match self {
            Caller::Publish => Credential::Publish,
            Caller::Device { .. } => Credential::Device,
            Caller::Session { .. } => Credential::Session,
        }
    }
}

async fn handle(req: Request, env: &Env) -> Result<Response> {
    let method = req.method();
    let path = req.path();
    let routed = route(&method, &path);

    // Endpoints open to anyone skip the credential check.
    if let Ok(route) = &routed
        && route.credential() == Credential::None
    {
        if !origin_ok(&req, env, &method, &path)? {
            return error(403, "forbidden");
        }
        return dispatch(req, env, route, None).await;
    }

    // Credentials are checked before an unknown path is answered, so unknown
    // paths reveal nothing to anonymous callers.
    let Some(caller) = resolve_caller(&req, env).await? else {
        return error(401, "unauthorized");
    };
    let route = match routed {
        Ok(route) => route,
        Err(status) => return error(status, status_error(status)),
    };
    if route.credential() != caller.credential() || !origin_ok(&req, env, &method, &path)? {
        return error(403, "forbidden");
    }
    dispatch(req, env, &route, Some(caller)).await
}

/// Whether a write under `/api/` comes from the web app's origin; true for
/// every other request.
fn origin_ok(req: &Request, env: &Env, method: &Method, path: &str) -> Result<bool> {
    if !web::needs_origin(method, path) {
        return Ok(true);
    }
    let web_origin = env
        .var("WEB_ORIGIN")
        .map(|v| v.to_string())
        .unwrap_or_default();
    let origin = req.headers().get("Origin")?;
    Ok(web::origin_allowed(origin.as_deref(), &web_origin))
}

/// Finds the caller from the `Authorization` header (publish or device token)
/// or, without that header, from the session cookie. `None` when neither holds
/// a valid credential. Only SHA-256 hex of a device or session token is sent
/// to the database.
async fn resolve_caller(req: &Request, env: &Env) -> Result<Option<Caller>> {
    let header = req.headers().get("Authorization")?;
    if header.is_some() {
        // An unset secret reads as empty, which never matches.
        let publish = env
            .secret("PUBLISH_TOKEN")
            .map(|s| s.to_string())
            .unwrap_or_default();
        return match auth::classify(header.as_deref(), &publish) {
            None => Ok(None),
            Some(Bearer::Publish) => Ok(Some(Caller::Publish)),
            Some(Bearer::Other(token)) => {
                let token_hash = auth::sha256_hex(token.as_bytes());
                let user = user_for(env, "device_user", &token_hash).await?;
                Ok(user.map(|user| Caller::Device { user, token_hash }))
            }
        };
    }

    let cookie = req.headers().get("Cookie")?;
    let Some(token) = auth::session_cookie(cookie.as_deref()) else {
        return Ok(None);
    };
    let token_hash = auth::sha256_hex(token.as_bytes());
    let user = user_for(env, "web_session_user", &token_hash).await?;
    Ok(user.map(|user| Caller::Session { user, token_hash }))
}

/// Calls `device_user` or `web_session_user` with a token hash.
async fn user_for(env: &Env, function: &str, token_hash: &str) -> Result<Option<UserId>> {
    let args = json!({ "p_token_hash": token_hash }).to_string();
    let user: Option<String> = supabase::rpc(env, function, args).await?;
    Ok(user.as_deref().and_then(UserId::parse))
}

async fn dispatch(
    req: Request,
    env: &Env,
    route: &Route<'_>,
    caller: Option<Caller>,
) -> Result<Response> {
    let (user, token_hash) = match caller {
        Some(Caller::Device { user, token_hash } | Caller::Session { user, token_hash }) => {
            (Some(user), token_hash)
        }
        Some(Caller::Publish) | None => (None, String::new()),
    };
    // Every device and session route runs with the caller's user id; the
    // credential check above guarantees it is present for them.
    let user = || {
        user.clone()
            .ok_or_else(|| Error::from("route needs a user"))
    };

    match *route {
        Route::PostItems => items::post(req, env).await,
        Route::ListPacks => packs::list(env).await,
        Route::CreatePack => packs::create(req, env).await,
        Route::GetPack(slug) => packs::info(env, slug).await,
        Route::UpdatePack(slug) => packs::update(req, env, slug).await,
        Route::ImportPack(slug) => packs::import(req, env, slug).await,

        Route::GetItems => items::list(env, &user()?).await,
        Route::GetEvents => events::list(req, env, &user()?).await,
        Route::PatchItem(id) => items::patch(req, env, &user()?, id).await,
        Route::DeleteItem(id) => items::delete(env, &user()?, id).await,
        Route::MarkItemKnown(id) => account::mark_item_known(env, &user()?, id).await,
        Route::Me => account::me(env, &user()?).await,
        Route::PatchMe => account::update_timezone(req, env, &user()?).await,
        Route::LoginCode => account::login_code(env, &user()?).await,
        Route::DeleteDevice => account::delete_device(env, &token_hash).await,

        Route::Register => account::register(req, env).await,
        Route::Login => web::login(req, env).await,

        Route::Logout => web::logout(env, &token_hash).await,
        Route::GetWebMe => web::me(env, &user()?).await,
        Route::PatchWebMe => web::update_me(req, env, &user()?).await,
        Route::Store => web::store(env, &user()?).await,
        Route::StorePack(slug) => web::store_pack(env, &user()?, slug).await,
        Route::AcquirePack(id) => web::acquire_pack(env, &user()?, id).await,
        Route::SetPack(id) => web::set_pack(req, env, &user()?, id).await,
        Route::Words => web::words(req, env, &user()?).await,
        Route::MarkKnown => web::mark_known(req, env, &user()?).await,
        Route::UnmarkKnown(pack, word) => web::unmark_known(env, &user()?, pack, word).await,
        Route::AdminUsers => web::admin_users(env, &user()?).await,
        Route::AdminPacks => web::admin_packs(env, &user()?).await,
        Route::AdminUpdatePack(slug) => web::admin_update_pack(req, env, &user()?, slug).await,
    }
}

#[derive(Debug, PartialEq, Eq)]
enum Route<'a> {
    // Publish token.
    PostItems,
    ListPacks,
    CreatePack,
    GetPack(&'a str),
    UpdatePack(&'a str),
    ImportPack(&'a str),
    // Device token.
    GetItems,
    GetEvents,
    PatchItem(&'a str),
    DeleteItem(&'a str),
    MarkItemKnown(&'a str),
    Me,
    PatchMe,
    LoginCode,
    DeleteDevice,
    // No credential.
    Register,
    Login,
    // Web session.
    Logout,
    GetWebMe,
    PatchWebMe,
    Store,
    StorePack(&'a str),
    AcquirePack(&'a str),
    SetPack(&'a str),
    Words,
    MarkKnown,
    UnmarkKnown(&'a str, &'a str),
    AdminUsers,
    AdminPacks,
    AdminUpdatePack(&'a str),
}

impl Route<'_> {
    /// The credential an endpoint requires. Admin routes also need the session
    /// user to be the owner, which their handlers check.
    fn credential(&self) -> Credential {
        match self {
            Route::PostItems
            | Route::ListPacks
            | Route::CreatePack
            | Route::GetPack(_)
            | Route::UpdatePack(_)
            | Route::ImportPack(_) => Credential::Publish,
            Route::GetItems
            | Route::GetEvents
            | Route::PatchItem(_)
            | Route::DeleteItem(_)
            | Route::MarkItemKnown(_)
            | Route::Me
            | Route::PatchMe
            | Route::LoginCode
            | Route::DeleteDevice => Credential::Device,
            Route::Register | Route::Login => Credential::None,
            Route::Logout
            | Route::GetWebMe
            | Route::PatchWebMe
            | Route::Store
            | Route::StorePack(_)
            | Route::AcquirePack(_)
            | Route::SetPack(_)
            | Route::Words
            | Route::MarkKnown
            | Route::UnmarkKnown(..)
            | Route::AdminUsers
            | Route::AdminPacks
            | Route::AdminUpdatePack(_) => Credential::Session,
        }
    }
}

/// Maps a request to its endpoint, or to the 404 or 405 status to answer.
///
/// An item or pack id that is not a UUID cannot name a row, and a pack slug
/// that fails the slug check cannot name a pack, so both are 404 and never
/// reach PostgREST.
fn route<'a>(method: &Method, path: &'a str) -> std::result::Result<Route<'a>, u16> {
    if let Some(rest) = path.strip_prefix("/api/") {
        return api_route(method, rest);
    }
    match path {
        "/items" => match method {
            Method::Post => Ok(Route::PostItems),
            Method::Get => Ok(Route::GetItems),
            _ => Err(405),
        },
        "/packs" => match method {
            Method::Get => Ok(Route::ListPacks),
            Method::Post => Ok(Route::CreatePack),
            _ => Err(405),
        },
        "/events" => only(method, Method::Get, Route::GetEvents),
        "/account/register" => only(method, Method::Post, Route::Register),
        "/me" => match method {
            Method::Get => Ok(Route::Me),
            Method::Patch => Ok(Route::PatchMe),
            _ => Err(405),
        },
        "/me/login-code" => only(method, Method::Post, Route::LoginCode),
        "/me/device" => only(method, Method::Delete, Route::DeleteDevice),
        _ if path.starts_with("/packs/") => pack_route(method, &path["/packs/".len()..]),
        _ => item_route(method, path.strip_prefix("/items/").ok_or(404u16)?),
    }
}

/// Routes `/items/{id}` and `/items/{id}/known`; `rest` follows `/items/`.
fn item_route<'a>(method: &Method, rest: &'a str) -> std::result::Result<Route<'a>, u16> {
    let (id, known) = match rest.split_once('/') {
        None => (rest, false),
        Some((id, "known")) => (id, true),
        Some(_) => return Err(404),
    };
    if !items::is_uuid(id) {
        return Err(404);
    }
    match (method, known) {
        (Method::Patch, false) => Ok(Route::PatchItem(id)),
        (Method::Delete, false) => Ok(Route::DeleteItem(id)),
        (Method::Post, true) => Ok(Route::MarkItemKnown(id)),
        _ => Err(405),
    }
}

/// Routes `/packs/{slug}` and `/packs/{slug}/import`; `rest` follows `/packs/`.
fn pack_route<'a>(method: &Method, rest: &'a str) -> std::result::Result<Route<'a>, u16> {
    let (slug, import) = match rest.split_once('/') {
        None => (rest, false),
        Some((slug, "import")) => (slug, true),
        Some(_) => return Err(404),
    };
    if !packs::is_slug(slug) {
        return Err(404);
    }
    match (method, import) {
        (Method::Get, false) => Ok(Route::GetPack(slug)),
        (Method::Patch, false) => Ok(Route::UpdatePack(slug)),
        (Method::Post, true) => Ok(Route::ImportPack(slug)),
        _ => Err(405),
    }
}

/// Routes the web API; `rest` follows `/api/`.
fn api_route<'a>(method: &Method, rest: &'a str) -> std::result::Result<Route<'a>, u16> {
    let segments: Vec<&'a str> = rest.split('/').collect();
    match segments.as_slice() {
        ["login"] => only(method, Method::Post, Route::Login),
        ["logout"] => only(method, Method::Post, Route::Logout),
        ["me"] => match method {
            Method::Get => Ok(Route::GetWebMe),
            Method::Patch => Ok(Route::PatchWebMe),
            _ => Err(405),
        },
        ["store"] => only(method, Method::Get, Route::Store),
        ["store", slug] if packs::is_slug(slug) => {
            only(method, Method::Get, Route::StorePack(slug))
        }
        ["library", id] if items::is_uuid(id) => match method {
            Method::Post => Ok(Route::AcquirePack(id)),
            Method::Put => Ok(Route::SetPack(id)),
            _ => Err(405),
        },
        ["words"] => only(method, Method::Get, Route::Words),
        ["known"] => only(method, Method::Post, Route::MarkKnown),
        ["known", pack, word] if items::is_uuid(pack) && !word.is_empty() => {
            only(method, Method::Delete, Route::UnmarkKnown(pack, word))
        }
        ["admin", "users"] => only(method, Method::Get, Route::AdminUsers),
        ["admin", "packs"] => only(method, Method::Get, Route::AdminPacks),
        ["admin", "packs", slug] if packs::is_slug(slug) => {
            only(method, Method::Patch, Route::AdminUpdatePack(slug))
        }
        _ => Err(404),
    }
}

/// `route` when `method` is the one the path allows, else 405.
fn only<'a>(
    method: &Method,
    allowed: Method,
    route: Route<'a>,
) -> std::result::Result<Route<'a>, u16> {
    if *method == allowed {
        Ok(route)
    } else {
        Err(405)
    }
}

fn status_error(status: u16) -> &'static str {
    match status {
        404 => "not found",
        _ => "method not allowed",
    }
}

/// Reads a JSON request body; `None` when it is not JSON of the expected shape.
pub(crate) async fn read_json<T: DeserializeOwned>(req: &mut Request) -> Result<Option<T>> {
    Ok(serde_json::from_slice(&req.bytes().await?).ok())
}

pub(crate) fn json_response<T: Serialize>(status: u16, body: &T) -> Result<Response> {
    Ok(Response::from_json(body)?.with_status(status))
}

pub(crate) fn error(status: u16, code: &str) -> Result<Response> {
    json_response(status, &json!({ "error": code }))
}

pub(crate) fn no_content() -> Result<Response> {
    Ok(Response::empty()?.with_status(204))
}

#[cfg(test)]
mod tests {
    use super::*;

    const ID: &str = "0b7a3c9e-5f0d-4c1e-9a2b-3c4d5e6f7a8b";

    #[test]
    fn endpoints_resolve() {
        assert_eq!(route(&Method::Post, "/items"), Ok(Route::PostItems));
        assert_eq!(route(&Method::Get, "/items"), Ok(Route::GetItems));
        assert_eq!(route(&Method::Get, "/events"), Ok(Route::GetEvents));
        assert_eq!(route(&Method::Get, "/packs"), Ok(Route::ListPacks));
        assert_eq!(route(&Method::Post, "/packs"), Ok(Route::CreatePack));
        assert_eq!(
            route(&Method::Get, "/packs/english"),
            Ok(Route::GetPack("english"))
        );
        assert_eq!(
            route(&Method::Patch, "/packs/english"),
            Ok(Route::UpdatePack("english"))
        );
        assert_eq!(
            route(&Method::Post, "/packs/import-test/import"),
            Ok(Route::ImportPack("import-test"))
        );
        let path = format!("/items/{ID}");
        assert_eq!(route(&Method::Patch, &path), Ok(Route::PatchItem(ID)));
        assert_eq!(route(&Method::Delete, &path), Ok(Route::DeleteItem(ID)));
    }

    #[test]
    fn only_publishing_and_packs_need_the_publish_token() {
        assert_eq!(Route::PostItems.role(), Role::Publish);
        assert_eq!(Route::ListPacks.role(), Role::Publish);
        assert_eq!(Route::CreatePack.role(), Role::Publish);
        assert_eq!(Route::GetPack("english").role(), Role::Publish);
        assert_eq!(Route::UpdatePack("english").role(), Role::Publish);
        assert_eq!(Route::ImportPack("english").role(), Role::Publish);
        assert_eq!(Route::GetItems.role(), Role::Client);
        assert_eq!(Route::GetEvents.role(), Role::Client);
        assert_eq!(Route::PatchItem(ID).role(), Role::Client);
        assert_eq!(Route::DeleteItem(ID).role(), Role::Client);
    }

    #[test]
    fn unknown_paths_are_404() {
        assert_eq!(route(&Method::Get, "/"), Err(404));
        assert_eq!(route(&Method::Get, "/nope"), Err(404));
        assert_eq!(route(&Method::Get, "/items/"), Err(404));
        assert_eq!(route(&Method::Get, "/events/1"), Err(404));
        assert_eq!(route(&Method::Post, "/vocab"), Err(404));
        assert_eq!(route(&Method::Get, "/packs/"), Err(404));
        assert_eq!(route(&Method::Post, "/packs/english/import/"), Err(404));
        assert_eq!(route(&Method::Post, "/packs/english/export"), Err(404));
        assert_eq!(route(&Method::Get, "/packs/english/x/import"), Err(404));
        assert_eq!(route(&Method::Patch, &format!("/items/{ID}/x")), Err(404));
    }

    #[test]
    fn the_removed_vocab_words_endpoint_is_404() {
        for method in [Method::Post, Method::Get, Method::Put, Method::Delete] {
            assert_eq!(route(&method, "/vocab/words"), Err(404));
        }
        assert_eq!(route(&Method::Post, "/vocab/words/"), Err(404));
    }

    #[test]
    fn invalid_pack_slugs_are_404() {
        for path in [
            "/packs/English",
            "/packs/-x",
            "/packs/a_b",
            "/packs/a%20b/import",
        ] {
            assert_eq!(route(&Method::Get, path), Err(404), "{path}");
            assert_eq!(route(&Method::Post, path), Err(404), "{path}");
        }
        let long = format!("/packs/{}/import", "a".repeat(64));
        assert_eq!(route(&Method::Post, &long), Err(404));
    }

    #[test]
    fn non_uuid_item_ids_are_404() {
        assert_eq!(route(&Method::Patch, "/items/abc"), Err(404));
        assert_eq!(route(&Method::Delete, "/items/1"), Err(404));
        assert_eq!(
            route(
                &Method::Delete,
                "/items/0b7a3c9e-5f0d-4c1e-9a2b-3c4d5e6f7a8b&x"
            ),
            Err(404)
        );
    }

    #[test]
    fn wrong_methods_are_405() {
        assert_eq!(route(&Method::Delete, "/items"), Err(405));
        assert_eq!(route(&Method::Post, "/events"), Err(405));
        assert_eq!(route(&Method::Delete, "/packs"), Err(405));
        assert_eq!(route(&Method::Post, "/packs/english"), Err(405));
        assert_eq!(route(&Method::Delete, "/packs/english"), Err(405));
        assert_eq!(route(&Method::Get, "/packs/english/import"), Err(405));
        assert_eq!(route(&Method::Get, &format!("/items/{ID}")), Err(405));
    }
}
