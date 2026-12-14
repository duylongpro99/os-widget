//! Credentials: the publish bearer token, device bearer tokens and the web
//! session cookie, plus the token, code and hash helpers they need.
//!
//! Device tokens, session tokens and sign-in codes never leave the Worker in
//! clear: the database only sees their SHA-256 hex.

use sha2::{Digest, Sha256};
use worker::{js_sys, web_sys};

/// Which credential an endpoint requires.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Credential {
    /// The publish token: publishing items and managing packs.
    Publish,
    /// A Mac's device token: its user's items, events and account.
    Device,
    /// A web session cookie: the marketplace API.
    Session,
    /// Anyone: registering a Mac and signing in on the web.
    None,
}

/// What a request's `Authorization` header carries.
#[derive(Debug, PartialEq, Eq)]
pub enum Bearer<'a> {
    /// The publish token.
    Publish,
    /// Any other token: a device token if the database knows its hash.
    Other(&'a str),
}

/// Name of the web session cookie.
pub const SESSION_COOKIE: &str = "wu_session";

/// Lifetime of a web session, in seconds (30 days).
pub const SESSION_MAX_AGE_SECS: u64 = 30 * 24 * 60 * 60;

/// Lifetime of a sign-in code, in seconds.
pub const LOGIN_CODE_TTL_SECS: u64 = 5 * 60;

/// Longest bearer token or cookie value looked at; a longer one cannot be ours
/// and is refused before it is hashed or sent anywhere.
const MAX_TOKEN_LEN: usize = 512;

/// Reads the `Authorization` header.
///
/// The scheme name `Bearer` matches in any letter case. Returns `None` for a
/// missing or malformed header. The publish token is compared in constant time;
/// an empty publish secret never matches, so an unset secret grants nothing.
pub fn classify<'a>(header: Option<&'a str>, publish_token: &str) -> Option<Bearer<'a>> {
    // The auth scheme name is case-insensitive (RFC 9110 §11.1).
    let (scheme, token) = header?.split_once(' ')?;
    if !scheme.eq_ignore_ascii_case("Bearer") || !is_token_shaped(token) {
        return None;
    }
    if !publish_token.is_empty() & constant_time_eq(token.as_bytes(), publish_token.as_bytes()) {
        Some(Bearer::Publish)
    } else {
        Some(Bearer::Other(token))
    }
}

/// The value of the `wu_session` cookie in a `Cookie` header, if any.
pub fn session_cookie(header: Option<&str>) -> Option<&str> {
    header?
        .split(';')
        .filter_map(|pair| pair.trim().split_once('='))
        .find(|(name, _)| *name == SESSION_COOKIE)
        .map(|(_, value)| value)
        .filter(|value| is_token_shaped(value))
}

/// A token we could have issued: non-empty, bounded, printable ASCII without spaces.
fn is_token_shaped(token: &str) -> bool {
    !token.is_empty() && token.len() <= MAX_TOKEN_LEN && token.bytes().all(|b| b.is_ascii_graphic())
}

/// `Set-Cookie` value that starts a web session.
pub fn session_set_cookie(token: &str) -> String {
    format!(
        "{SESSION_COOKIE}={token}; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age={SESSION_MAX_AGE_SECS}"
    )
}

/// `Set-Cookie` value that clears the web session cookie.
pub fn session_clear_cookie() -> String {
    format!("{SESSION_COOKIE}=; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=0")
}

/// Lower-case hex SHA-256 of `data`.
pub fn sha256_hex(data: &[u8]) -> String {
    Sha256::digest(data)
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect()
}

/// The stored hash of a sign-in code: `sha256(user_id:code)`.
pub fn code_hash(user_id: &str, code: &str) -> String {
    sha256_hex(format!("{user_id}:{code}").as_bytes())
}

/// A new device or session token: 32 random bytes, base64url without padding.
pub fn new_token<E>(mut fill: impl FnMut(&mut [u8]) -> Result<(), E>) -> Result<String, E> {
    let mut bytes = [0u8; 32];
    fill(&mut bytes)?;
    Ok(base64url(&bytes))
}

/// A new 6-digit sign-in code. Each draw is a random `u32`; draws at or above
/// the largest multiple of 1,000,000 are thrown away, so every code is equally
/// likely (no modulo bias).
pub fn new_code<E>(mut fill: impl FnMut(&mut [u8]) -> Result<(), E>) -> Result<String, E> {
    const RANGE: u32 = 1_000_000;
    const LIMIT: u32 = u32::MAX - u32::MAX % RANGE;
    loop {
        let mut bytes = [0u8; 4];
        fill(&mut bytes)?;
        let n = u32::from_le_bytes(bytes);
        if n < LIMIT {
            return Ok(format!("{:06}", n % RANGE));
        }
    }
}

/// Fills `buf` from `crypto.getRandomValues`, the runtime's CSPRNG. Passed as
/// the `fill` of [`new_token`] and [`new_code`].
pub fn random_fill(buf: &mut [u8]) -> worker::Result<()> {
    use worker::wasm_bindgen::{JsCast, JsValue};
    let crypto: web_sys::Crypto =
        js_sys::Reflect::get(&js_sys::global(), &JsValue::from_str("crypto"))?.unchecked_into();
    crypto.get_random_values_with_u8_array(buf)?;
    Ok(())
}

/// Whether `s` is shaped like a sign-in code: exactly six ASCII digits.
pub fn is_code(s: &str) -> bool {
    s.len() == 6 && s.bytes().all(|b| b.is_ascii_digit())
}

/// Base64url (RFC 4648 §5) without padding.
fn base64url(bytes: &[u8]) -> String {
    const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let n = chunk
            .iter()
            .enumerate()
            .fold(0u32, |acc, (i, b)| acc | (u32::from(*b) << (16 - 8 * i)));
        for i in 0..=chunk.len() {
            out.push(char::from(ALPHABET[((n >> (18 - 6 * i)) & 0x3f) as usize]));
        }
    }
    out
}

/// Compares two byte strings without stopping at the first difference.
fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    let diff = a
        .iter()
        .zip(b)
        .fold(a.len() ^ b.len(), |acc, (x, y)| acc | usize::from(x ^ y));
    diff == 0
}

#[cfg(test)]
mod tests {
    use super::*;

    const PUBLISH: &str = "publish-secret";
    const CLIENT: &str = "client-secret";

    fn classify_header(header: Option<&str>) -> Option<Role> {
        classify(header, PUBLISH, CLIENT)
    }

    #[test]
    fn publish_token_gives_publish_role() {
        assert_eq!(
            classify_header(Some("Bearer publish-secret")),
            Some(Role::Publish)
        );
    }

    #[test]
    fn client_token_gives_client_role() {
        assert_eq!(
            classify_header(Some("Bearer client-secret")),
            Some(Role::Client)
        );
    }

    #[test]
    fn bearer_scheme_is_case_insensitive() {
        assert_eq!(
            classify_header(Some("bearer client-secret")),
            Some(Role::Client)
        );
        assert_eq!(
            classify_header(Some("BEARER publish-secret")),
            Some(Role::Publish)
        );
    }

    #[test]
    fn missing_header_is_rejected() {
        assert_eq!(classify_header(None), None);
    }

    #[test]
    fn malformed_header_is_rejected() {
        assert_eq!(classify_header(Some("client-secret")), None);
        assert_eq!(classify_header(Some("Basic client-secret")), None);
        assert_eq!(classify_header(Some("Bearer")), None);
        assert_eq!(classify_header(Some("Bearer ")), None);
        assert_eq!(classify_header(Some("")), None);
    }

    #[test]
    fn unknown_token_is_rejected() {
        assert_eq!(classify_header(Some("Bearer wrong")), None);
        assert_eq!(classify_header(Some("Bearer client-secre")), None);
        assert_eq!(classify_header(Some("Bearer client-secrets")), None);
        assert_eq!(classify_header(Some("Bearer  client-secret")), None);
    }

    #[test]
    fn empty_secret_never_matches() {
        assert_eq!(classify(Some("Bearer "), "", CLIENT), None);
        assert_eq!(classify(Some("Bearer "), PUBLISH, ""), None);
    }

    #[test]
    fn equal_secrets_match_nothing() {
        assert_eq!(classify(Some("Bearer same"), "same", "same"), None);
    }

    #[test]
    fn constant_time_eq_compares_length_and_bytes() {
        assert!(constant_time_eq(b"abc", b"abc"));
        assert!(!constant_time_eq(b"abc", b"abd"));
        assert!(!constant_time_eq(b"abc", b"ab"));
        assert!(constant_time_eq(b"", b""));
    }
}
