//! HTTP calls to the Worker's `/packs` routes, with the publish token.

use std::time::Duration;

use serde_json::Value;

const REQUEST_TIMEOUT: Duration = Duration::from_secs(60);

/// The server's answer: status and body, whatever the status.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Answer {
    pub status: u16,
    pub body: String,
}

impl Answer {
    pub fn json(&self) -> Option<Value> {
        serde_json::from_str(&self.body).ok()
    }
}

#[derive(Debug, Clone, Copy)]
enum Method {
    Get,
    Post,
    Patch,
}

pub struct Client {
    server: String,
    token: String,
    agent: ureq::Agent,
}

impl Client {
    /// `server` has no trailing slash.
    pub fn new(server: String, token: String) -> Self {
        // Status codes are answers to map, not transport errors.
        let agent = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .timeout_global(Some(REQUEST_TIMEOUT))
            .build()
            .into();
        Self {
            server,
            token,
            agent,
        }
    }

    /// `GET /packs`.
    pub fn list(&self) -> Result<Answer, String> {
        self.call(Method::Get, "/packs".into(), None)
    }

    /// `GET /packs/{slug}`.
    pub fn info(&self, slug: &str) -> Result<Answer, String> {
        self.call(Method::Get, format!("/packs/{slug}"), None)
    }

    /// `POST /packs` with the new pack.
    pub fn create(&self, pack: &Value) -> Result<Answer, String> {
        self.call(
            Method::Post,
            "/packs".into(),
            Some(pack.to_string().into_bytes()),
        )
    }

    /// `PATCH /packs/{slug}` with the keys to change.
    pub fn update(&self, slug: &str, patch: &Value) -> Result<Answer, String> {
        let body = patch.to_string().into_bytes();
        self.call(Method::Patch, format!("/packs/{slug}"), Some(body))
    }

    /// `POST /packs/{slug}/import?dry_run=…` with the import file as JSON bytes.
    /// The server requires `dry_run`, so it is always sent.
    pub fn import(&self, slug: &str, dry_run: bool, file: Vec<u8>) -> Result<Answer, String> {
        let path = format!("/packs/{slug}/import?dry_run={dry_run}");
        self.call(Method::Post, path, Some(file))
    }

    fn call(&self, method: Method, path: String, body: Option<Vec<u8>>) -> Result<Answer, String> {
        let url = format!("{}{path}", self.server);
        let auth = format!("Bearer {}", self.token);
        let body = body.unwrap_or_default();
        let result = match method {
            Method::Get => self.agent.get(&url).header("Authorization", &auth).call(),
            Method::Post => self
                .agent
                .post(&url)
                .header("Authorization", &auth)
                .header("Content-Type", "application/json")
                .send(&body[..]),
            Method::Patch => self
                .agent
                .patch(&url)
                .header("Authorization", &auth)
                .header("Content-Type", "application/json")
                .send(&body[..]),
        };
        let mut response = result.map_err(|e| format!("request to {url} failed: {e}"))?;
        let status = response.status().as_u16();
        let body = response
            .body_mut()
            .read_to_string()
            .map_err(|e| format!("HTTP {status}: cannot read response from {url}: {e}"))?;
        Ok(Answer { status, body })
    }
}
