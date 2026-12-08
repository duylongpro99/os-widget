---
phase: 1
title: "Clerk dev instance and JWT verify spike"
status: pending
priority: P1
effort: "4h"
dependencies: []
---

# Phase 1: Clerk dev instance and JWT verify spike

## Goal

Prove, on a deployed Worker and with a real token from the Clerk development instance, that verifying a Clerk
session JWT in Rust through WebCrypto fits the free plan's CPU budget, and that the custom claims carry the
verified email. The verification module written here becomes the production module in phase 3.

## Context

- Research: [clerk-auth-realtime](../reports/researcher-261202-2146-clerk-auth-realtime.md) §1-§3 (claims, PEM,
  WebCrypto size +5 KB gz, CPU [UNVERIFIED]).
- Current auth runs before routing (`crates/worker/src/lib.rs:37-53`); Worker deps `crates/worker/Cargo.toml`.
- CPU baseline (`docs/architecture.md` §8): warm requests p50 2-3 ms, cold isolates 16-21 ms, none blocked.
- Gate: the brainstorm's residual risk "Kiểm JWT Clerk … chưa thử".

## Files

- Create: `crates/worker/src/clerk.rs` (claim parsing and checks, pure; signature verify behind
  `#[cfg(target_arch = "wasm32")]`)
- Modify: `crates/worker/Cargo.toml` (`web-sys` features `Crypto`, `SubtleCrypto`, `CryptoKey`,
  `WorkerGlobalScope`; `js-sys`; `wasm-bindgen-futures`; `base64`)
  <!-- Updated: Red Team 2026-12-02 - randomness source -->
  The same `Crypto` handle later serves `getRandomValues` for tokens (phase 3); the `getrandom` JS backend is
  not in `Cargo.lock:306-314` and is not used.
- Modify: `crates/worker/src/lib.rs` (spike route `GET /api/whoami`, dispatched before the token check)
- Create: `web/spike.html` (Clerk sign-in, then calls `/api/whoami` with `Authorization: Bearer`)
- Create: `plans/261202-1503-multi-user-web-app/reports/spike-clerk-jwt.md`

## Tasks & Steps

1. [ ] **[operator]** Create a Clerk application (development instance). User & authentication: only Google
   under SSO connections; email, phone, username and password off; User permissions: turn off "Allow users to
   change their email address". Sessions → Customize session token:
   `{"email": "{{user.primary_email_address}}", "email_verified": "{{user.email_verified}}"}`. Record the
   publishable key, Frontend API URL, PEM public key and its `kid` (API keys page / JWKS) in the report (all
   public values).
2. [ ] `clerk.rs`: split the token, base64url-decode header and payload, check `alg == "RS256"`,
   `kid == CLERK_KID`, `exp > now - 5 s`, `nbf <= now + 5 s`, `azp == WEB_ORIGIN`, `iss == CLERK_ISSUER`;
   return `Claims { sub, email, email_verified }`.
   <!-- Updated: Red Team 2026-12-02 - email_verified required -->
   `email_verified` must be exactly JSON `true` (or the string `"true"` if that is what the template renders;
   record which). If the claim cannot be produced at all, the gate fails.
3. [ ] Signature: import the SPKI DER from `CLERK_PEM_PUBLIC_KEY` once per isolate (`thread_local!` holding
   `OnceCell<CryptoKey>`), algorithm `RSASSA-PKCS1-v1_5` / `SHA-256` passed as plain `js_sys::Object`;
   `subtle.verify` over `header.payload`. Obtain `crypto` from the global scope (`js_sys::global()` cast to
   `WorkerGlobalScope`).
4. [ ] Unit tests (native): every claim check rejects (wrong alg, kid, expired, not yet valid, wrong azp, wrong
   iss, malformed segments, bad base64) and the skew boundaries; a fixture token payload decodes.
5. [ ] Deploy as a **separate** Worker so the live one is untouched:
   `npx wrangler deploy --name os-widget-spike` with an `[assets] directory = "../../web"` override in a
   throwaway `wrangler.spike.toml` (not committed) and `--var` for `CLERK_PEM_PUBLIC_KEY`, `CLERK_KID`,
   `CLERK_ISSUER`, `WEB_ORIGIN` (the spike's `workers.dev` origin). **[operator]** add that origin to the Clerk
   dev instance's allowed origins if the dashboard asks.
6. [ ] Sign in on `spike.html`; call `/api/whoami` 150 times sequentially with fresh tokens (the page loops
   `getToken()` + fetch) and once after an idle gap long enough for a new isolate.
   <!-- Updated: Red Team 2026-12-02 - mark cold requests -->
   `/api/whoami` returns and logs `first_in_isolate` (a `thread_local` flag), so cold requests can be separated. Read CPU from Workers
   observability (`wrangler tail --format json` field `cpuTime`, or the dashboard).
7. [ ] Record: bundle size delta (`build/` before and after), warm p50/p99 CPU (cold excluded, information
   only), cold CPU, the real `iss` and
   `azp` values, the claim types, and whether `exceededCpu` ever appears. Then `npx wrangler delete --name
   os-widget-spike`.

## Verification

- `cargo test -p os-widget-worker`
- `cd crates/worker && worker-build --release` builds.
- Report holds the numbers in task 7.

## Gate (stop-and-replan)

<!-- Updated: Red Team 2026-12-02 - gate on enforced signal, not a CPU number -->
The existing baseline is already above 10 ms at p99 (`docs/architecture.md:382`: `POST /items` p99 11 ms, cold
16-21 ms), so the gate is Cloudflare's enforced signal, not a CPU figure. CPU numbers are reported, not gated.

- **Pass:** all requests (≥ 150 plus cold ones) end with outcome `ok` and none shows `exceededCpu`, **and** a
  real token carries `email` and `email_verified: true`. Continue to phase 2.
- **Fail:** any `exceededCpu` or non-`ok` outcome caused by verification, or no verified-email claim. Stop and
  bring options to the operator (for CPU: verify once per session and issue a short-lived Worker HMAC cookie).
  Do not start phase 2.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| `{{user.email_verified}}` does not resolve in session-token customization | claim missing or literal text | Gate fails; stop and ask the operator. No "email only" fallback. <!-- Updated: Red Team 2026-12-02 - no fallback --> |
| `iss` differs from the Frontend API URL | whoami rejects a fresh token with `iss` | Use the value observed in the real token for `CLERK_ISSUER`. |
| web-sys signature churn | build error on `RsaHashedImportParams` | Pass algorithm objects as `js_sys::Object` with `Reflect::set` (research adoption note). |
| Dashboard refuses zero identifiers besides Google | cannot save | Stop and ask the operator; Google stays the only identifier requirement, no email-identifier fallback. <!-- Updated: Red Team 2026-12-02 - Google only --> |

## Rollback

Delete the spike Worker; nothing live changed.
