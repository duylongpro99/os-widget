# Research: Clerk auth in a Rust Worker, device linking, per-user Realtime signals

Date: 2026-12-02. Scope: read-only research for the multi-user change. Nothing in the repo was modified.
The binary sizes below were measured locally. Everything else is cited, and anything inferred is marked [UNVERIFIED].

## Recommendations (ranked)

1. **JWT verification.** Verify Clerk session JWTs with **WebCrypto (`SubtleCrypto.verify`, RSASSA-PKCS1-v1_5/SHA-256) through `web-sys`**.
   - Store Clerk's public key as a Worker var (JWK JSON) instead of fetching the JWKS.
   - Import it once per isolate and cache the `CryptoKey` in a `thread_local!`.
   - Check `alg == RS256`, `kid`, `exp`, `nbf` (allow a few seconds of skew), `azp` ∈ {web origin}, and `iss == Clerk Frontend API URL`.
   - Do not use `jsonwebtoken`. It does compile to wasm32, but it adds about 780 KB raw (+264 KB gzip) to the bundle, compared with about 28 KB for the WebCrypto path.
2. **Admin email.** Get the email by **customizing the session token**: add `{"email":"{{user.primary_email_address}}","email_verified":"{{user.email_verified}}"}`. This needs no Backend API call and no extra CPU or latency. The admin is the user whose `email_verified` is true and whose email matches `ADMIN_EMAIL`. Also turn off "Allow users to change their email address".
3. **Clerk setup.** Enable only Google, and turn off the email, phone, username and password strategies.
   - The **dev instance** (shared Google credentials, 100-user cap) is fine for building.
   - **Production requires a domain you own** plus your own Google OAuth client. `*.workers.dev` and `*.pages.dev` will not work for production.
   - The Hobby plan allows 50,000 MRU per app.
4. **Web app hosting.** Serve the static web app **from the same Worker using Workers Static Assets on the same custom domain**. This removes CORS entirely, and asset requests are free and do not invoke the Worker.
5. **Device link.** Use a one-time code with PKCE (S256) and `state`. The device token never appears in a URL. The custom-scheme callback carries only a short-lived code that is useless without the app's verifier.
   - Device tokens are 32 random bytes, stored as plain SHA-256. NIST only requires salted, slow hashing for secrets under 112 bits.
   - Revoke a device by deleting its row.
6. **Realtime isolation.** The smallest working fix is **Broadcast from the database to a per-user secret topic over a public channel**:
   - A trigger on `events` calls `realtime.send(..., private => false)`.
   - Revoke anon `SELECT` on `events` and drop `events` from the publication.
   - This needs no JWT minting and no RLS on `realtime.messages`.
   - The upgrade path if you want real authorization: private channels plus a Worker-minted ES256 Supabase JWT (§5b). The current `postgres_changes` filter idea (§5a) **protects nothing**.

---

## 1. Verifying Clerk session JWTs in a wasm32 Worker

**What Clerk says.** The manual-verification steps are:
- check the algorithm (RS256);
- verify the signature with the instance public key;
- check `exp`/`nbf`;
- check that `azp` equals one of your origins;
- optionally check `sts`.

The JWKS lives at `https://api.clerk.com/v1/jwks` (Backend API) or `<Frontend API URL>/.well-known/jwks.json`. Clerk also shows a PEM public key for "networkless" verification. Source: https://clerk.com/docs/guides/sessions/manual-jwt-verification

The page does not list `iss`. Checking `iss` against the Frontend API URL is cheap defense in depth [UNVERIFIED that `iss` equals the FAPI URL exactly; confirm from a real token]. Clerk's production guide strongly recommends `authorizedParties` (`azp`) to stop subdomain cookie-leak attacks: https://clerk.com/docs/guides/development/deployment/production

**Token lifetime.** Session tokens live 60 s, and ClerkJS refreshes them every 50 s: https://clerk.com/docs/guides/how-clerk-works/overview. The web app must call `getToken()` before every request and must not cache the token.

**Options compared** (crate versions are from crates.io on 2026-12-02):

| Option | Compiles to wasm32-unknown-unknown | Size delta (measured) | CPU | Notes |
|---|---|---|---|---|
| (a) WebCrypto via `web-sys` (`SubtleCrypto.importKey("jwk")` + `verify`) | Yes. Built locally against `worker 0.9.0` and `web-sys 0.3.107` | **+27.8 KB raw / +5.0 KB gzip** | Native V8/BoringSSL. The RSA-2048 verify (e=65537) is far below 1 ms [UNVERIFIED: not benchmarked] | Async (two `JsFuture`s). Parse the header, payload and claims yourself with `serde_json` plus base64url. About 60 lines of code. |
| (b1) `jsonwebtoken 12.0.0`, `rust_crypto` feature | Yes. Needs `getrandom 0.4` with `wasm_js`. Built locally | **+783.7 KB raw / +263.8 KB gzip** | Pure-Rust `rsa 0.10` bigint math in wasm. Likely sub-ms to low-ms [UNVERIFIED] | Pulls in ed25519-dalek, p256, p384, hmac, rsa. The `aws_lc_rs` backend is C and does not target wasm32-unknown-unknown. You can plug in a custom `CryptoProvider`, but the API is sync, so it cannot wrap async WebCrypto. |
| (b2) `jwt-compact 0.8.0` + `rsa` | Likely yes | Not measured; similar `rsa` bigint cost | Same as b1 | Last release 2024-09, so it has the highest abandonment risk. |

How the sizes were measured: a minimal `worker 0.9` cdylib (opt-level "s", LTO, strip) measured 773,790 B raw / 185,896 B gz before `wasm-bindgen`. Adding WebCrypto gave 801,607 B / 190,907 B. Adding jsonwebtoken gave 1,557,505 B / 449,701 B. jsonwebtoken backends: https://github.com/Keats/jsonwebtoken (README, Cargo.toml).

Cloudflare has no compressed-size limit; the limits are 64 MiB uncompressed and a **1 s startup limit**. A larger wasm module still means a slower cold start: https://developers.cloudflare.com/workers/platform/limits/

**JWKS fetching and caching (ranked):**
1. **Env var** `CLERK_JWK` (the single JWK from `/.well-known/jwks.json`). This means no fetch and no cache. Import the key on first use per isolate and keep the `CryptoKey` in a `thread_local! { static KEY: OnceCell<CryptoKey> }`. Reject a token whose `kid` does not match, and log it. Clerk key rotation is a rare manual event, so redeploying is acceptable.
2. If you want rotation without a redeploy, fetch the JWKS **only when `kid` misses** and keep the result in the same isolate global. The Cache API is unnecessary because the key set is tiny and the isolate already persists. Fetch wait time is not CPU time.

**Default claims and email.** The v2 session token carries `azp, exp, fva, iat, iss, jti, nbf, sid, sub, v, pla, fea, sts`, and **no email**: https://clerk.com/docs/guides/sessions/session-tokens

You can add custom claims under Dashboard → Sessions → Customize session token, or with `npx clerk config patch`. Custom claims must stay under 1.2 KB. The documented example is `"primaryEmail":"{{user.primary_email_address}}"`: https://clerk.com/docs/guides/sessions/customize-session-tokens

The shortcodes `user.primary_email_address` and `user.email_verified` are listed at https://clerk.com/docs/guides/sessions/jwt-templates#available-shortcodes. The JWT templates page documents them; it is [UNVERIFIED] whether every one of them works in session-token customization. Test once in the dev instance.

Alternative: `GET https://api.clerk.com/v1/users/{sub}` with the secret key. This costs a network round-trip on every admin check, or a cache. Rejected because the custom claim is free.

Clerk lets you stop users from changing their email address (User model → User permissions): https://clerk.com/docs/guides/configure/auth-strategies/sign-up-sign-in-options. This closes the "change email to the admin's address" path. With Google as the only connection, the primary email is Google-verified anyway.

**Rejected options:** pure-Rust JWT crates (bundle size, with no CPU benefit), and verifying through the Backend API on every request (latency and rate limits).

## 2. Clerk configuration

**Google only.**
- Turn off the email, phone and username identifiers and Password under User & authentication.
- Enable Google under SSO connections: https://clerk.com/docs/guides/configure/auth-strategies/sign-up-sign-in-options
- [UNVERIFIED] whether the Dashboard accepts zero non-social identifiers. Verify in the Dashboard, because the docs do not say.
- If you later need to gate who can join, Access mode offers Open (`public`), Invite-only (`restricted`) and Waitlist: https://clerk.com/docs/guides/secure/restricting-access

**Plan.** Hobby (free) gives a 50,000 MRU limit per app, up to 3 social connections, and unlimited apps: https://clerk.com/pricing. Clerk bills monthly *retained* users, not MAU.

**Dev vs production:**
- **Dev instance.** Shared Google OAuth credentials with no setup. Default limit of 100 users. Uses an `accounts.dev` domain and a `__clerk_db_jwt` query-string "dev browser". Clerk says dev instances are "not suitable for production workloads": https://clerk.com/docs/guides/development/managing-environments
- **Production.** Requires "a domain you own" and DNS records. Social providers need your own credentials: "In production, these are not secure and you will need to provide your own": https://clerk.com/docs/guides/development/deployment/production
  - For Google you create an OAuth client and set the publishing status to "In production": https://clerk.com/docs/guides/configure/auth-strategies/social-connections/google. With only the openid/email/profile scopes, Google brand verification should be light [UNVERIFIED].
- **Cloudflare DNS gotcha.** The Clerk CNAME (`clerk.<domain>`) must be **"DNS only"** (grey cloud), or Clerk's DNS check fails (same production page).
- Production keys do not work on a host's preview domain (search summary of Clerk docs). So `workers.dev` and `pages.dev` are out for production, and the static app plus the Worker need a custom domain.
- After choosing a root domain, set up the **subdomain allowlist**, because FAPI accepts cross-origin requests from any subdomain by default (production page).

## 3. ClerkJS on a static site, and talking to the Worker

**Loading without a bundler.** Two script tags served from your Frontend API:
- `https://<FAPI>/npm/@clerk/ui@1/dist/ui.browser.js`
- `https://<FAPI>/npm/@clerk/clerk-js@6/dist/clerk.browser.js`, with `data-clerk-publishable-key`

Then call `await Clerk.load({ ui: { ClerkUI: window.__internal_ClerkUICtor } })`, followed by `Clerk.mountSignIn(el)`: https://clerk.com/docs/js-frontend/getting-started/quickstart

**Cross-origin requests.** "If the request is made from a different origin, you must manually pass the session token in the Authorization header", using `await Clerk.session.getToken()`. On the same origin, the token travels automatically in a cookie: https://clerk.com/docs/guides/development/making-requests

**Recommendation: same Worker, same origin.**
- Put the static build in Workers Static Assets (`assets.directory`).
- Route `/api/*` (or the existing paths) to the Rust Worker with `run_worker_first: ["/api/*", "/link/*"]`.
- Asset requests are "free and unlimited". Note that patterns in `run_worker_first` always invoke the Worker and count against the free request limit: https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/ and https://developers.cloudflare.com/workers/static-assets/routing/worker-script/

Even on the same origin, **send the token as `Authorization: Bearer`** rather than relying on the `__session` cookie. This keeps one code path with the macOS app, and avoids CSRF because no ambient credential is involved.

If you do split origins, the Worker must answer `OPTIONS` with `Access-Control-Allow-Origin: <exact web origin>` and `Access-Control-Allow-Headers: authorization, content-type`. Do not use credentials or a wildcard origin.

Whether the Rust `worker-build` output plus an `[assets]` block works without issues is [UNVERIFIED]. The docs show only JS examples, but assets are configured in wrangler and are independent of the script language.

## 4. Device-link flow

**Threat model.** A private-use scheme like `whatsup://` can be claimed by any app. RFC 8252 §8.1 says that because "multiple apps can typically register the same scheme", PKCE is required. §7.1 says schemes "MUST" be reverse-domain (for example `com.example.whatsup`); a bare `whatsup` does not comply: https://www.rfc-editor.org/rfc/rfc8252

**Recommended flow:**
1. The app generates `state` (32 random bytes) and `verifier` (32 random bytes), and sets `challenge = base64url(SHA-256(verifier))`.
2. The app opens `https://<domain>/link?state=…&challenge=…` with **`ASWebAuthenticationSession`**, not `NSWorkspace.open`. The session receives the callback itself instead of handing it to Launch Services. That narrows hijacking and gives a consent sheet [UNVERIFIED: Apple's page did not render, so check the exact macOS minimum, and whether `Callback.https` (macOS 14.4+) would let you use a universal-link-style HTTPS callback].
3. The web page signs in with Clerk, then calls `POST /link/start {challenge}` with the Clerk bearer token. The Worker stores a **one-time code** (32 random bytes, kept as SHA-256), together with `user_id`, `challenge`, `expires_at = now + 5 min` and `used = false`, and returns the code.
4. The page shows a "Link this Mac?" confirmation, which follows RFC 8252 §8.6 (no silent approval). It then redirects to `com.<you>.whatsup://link?code=…&state=…`.
5. The app checks `state`, then calls `POST /link/redeem {code, verifier, device_name}`, which is unauthenticated. The Worker then:
   - atomically marks the code used (`UPDATE … WHERE code_hash=$1 AND NOT used AND expires_at>now() RETURNING …`);
   - checks `SHA-256(verifier) == challenge`;
   - creates a device token (32 random bytes, base64url) and stores `SHA-256(token)`, `user_id`, `name`, `created_at` and `last_used_at`;
   - returns the token **once**, in the response body.
6. The app stores the token in Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).

**Token hashing.** NIST SP 800-63B-4 requires salted, slow hashing only for secrets "shorter than … 112 bits": https://pages.nist.gov/800-63-4/sp800-63b.html (look-up secrets). A 256-bit random token therefore needs only a fast approved hash, so **plain SHA-256 is fine**. Index the hash column for O(1) lookup. Google Apigee hashes OAuth tokens the same way: https://cloud.google.com/apigee/docs/api-platform/security/oauth/hashing-tokens

You can compute SHA-256 with `SubtleCrypto.digest`, which is async, or with the `sha2` crate. `sha2` is small and sync, and is the simpler choice inside existing sync auth code.

**Revocation.**
- Delete the device row; the next request gets a 401.
- Show a device list on the web, and add an admin "revoke all for user".
- Optionally update `last_used_at` at most once a day, to avoid a write on every request.
- If the app also holds a Supabase JWT or a secret topic (§5), rotate the user's topic or let the JWT expire as part of revocation.

## 5. Supabase Realtime per-user isolation (free plan)

**Current state** (`supabase/migrations/20261123000000_access_realtime_cleanup.sql`): `grant select on events to anon` with policy `using (true)`, and `events` is in `supabase_realtime`. Every app holding the publishable key receives every user's INSERTs.

**Free plan limits:** 200 concurrent connections, 100 msg/s, 100 joins/s, 100 channels per connection: https://supabase.com/docs/guides/realtime/limits. Also 2 million messages per month. Postgres Changes counts one message per listening client per change; Broadcast counts one sent plus one per recipient: https://supabase.com/docs/guides/platform/manage-your-usage/realtime-messages

**(a) `postgres_changes` filtered on a per-user channel-key column. Rejected: it gives no isolation.**
- Filters are an efficiency feature ("send each client only the events … it needs"). Authorization comes only from RLS, checked per subscriber: https://supabase.com/docs/guides/realtime/postgres-changes
- With `using (true)`, a client simply omits the filter and gets every row.
- RLS cannot see a subscriber's filter. Making RLS per-user needs a per-user JWT, which is option (b)'s cost anyway.
- DELETE events bypass RLS, and Postgres Changes is single-threaded per change × subscriber (same page).

**(b) Private Broadcast channels, RLS on `realtime.messages`, and a Worker-minted JWT. Correct, but more moving parts.**
- Clients join with `config.private = true`. Policies on `realtime.messages` use `realtime.topic()`.
- Enforcing private-only requires turning off "Allow public access".
- A JWT that is never refreshed via the `access_token` message disconnects the client at expiry. Revoked users keep receiving messages until then: https://supabase.com/docs/guides/realtime/authorization
- **Minting is supported.** The legacy JWT secret is "no longer recommended" but still works. Alternatively, **import your own ES256 private key** as a signing key and mint JWTs with `alg`/`kid` matching, `role: "authenticated"`, a short `exp`, and `sub`: https://supabase.com/docs/guides/auth/signing-keys
- Imported keys cannot be extracted afterwards, so keep your copy as a Worker secret. Signing ES256 with WebCrypto in the Worker is cheap.
- Policy sketch: `create policy on realtime.messages for select to authenticated using (realtime.topic() = 'user:' || (auth.jwt()->>'sub'))`.
- Added work:
  - a key import and rotation in Supabase;
  - a `/realtime-token` endpoint;
  - an app timer that refreshes the JWT and sends `access_token`;
  - Phoenix join-payload changes in `RealtimeSignal.swift`.
- [UNVERIFIED] Whether hosted Realtime accepts JWTs signed by an imported standby key that is *not yet active*. The docs describe minting with the imported key; to be safe, rotate the key to active. Supabase Auth is unused here, so making it active has no side effects [UNVERIFIED].
- Clerk third-party auth (https://supabase.com/docs/guides/auth/third-party/clerk) does not help the Mac app, which holds only the opaque device token and no Clerk session.

**(c) Broadcast from the database to a secret per-user topic on a public channel. Recommended as the smallest fix.**
1. Migration:
   - add `user_id` to `events`, and a per-user `signal_topic` (128+ random bits) to the users table;
   - `revoke select on events from anon`, drop the anon policy, and `alter publication supabase_realtime drop table events`;
   - add an `AFTER INSERT` trigger (`security definer`, `search_path = ''`) that runs `perform realtime.send(jsonb_build_object('seq', NEW.seq), 'signal', 'u:' || <topic>, false)`.
   - `realtime.send(payload, event, topic, private)` and the `private => false` public variant are documented at https://supabase.com/docs/guides/realtime/broadcast
2. The Worker returns `signal_topic` together with the device token during link redeem, or from `GET /me`.
3. The app joins `realtime:u:<topic>` with `config.broadcast` instead of `config.postgres_changes`, and treats any `broadcast` event as "fetch now". The app already fetches through the Worker, so no data moves over Realtime.

What it protects, and what it doesn't:
- A user can only receive signals for topics they know. Without the secret, other users see nothing.
- Anyone who learns a topic can listen to it, or send fake signals to it. A fake signal only triggers a harmless authenticated fetch from the Worker, and the payload carries only `seq`.
- Rotating `signal_topic` revokes a leaked topic.
- [UNVERIFIED] That public Realtime has no client-facing way to enumerate topics. I found no such API in the docs, but there is no explicit statement either.
- This is capability-by-secret, not authorization. If the threat model ever includes "a user's signals are confidential against a leaked topic", move to (b). The trigger in (c) moves over unchanged with `private => true`.

Free-plan fit: about 2 messages per event (1 sent + 1 recipient per device), which is well under 2 million per month. It also stops today's waste of delivering every change to every client.

## Trade-off matrix

| Decision | Option | Complexity | Size/CPU | Security | Rank |
|---|---|---|---|---|---|
| JWT verify | WebCrypto via web-sys | Low–med (async FFI) | +5 KB gz, native crypto | Full | **1** |
| | jsonwebtoken rust_crypto | Low | +264 KB gz, wasm bigint | Full | 2 |
| | jwt-compact + rsa | Med | ~same as above | Full, stale crate | 3 |
| Email claim | Session-token custom claim | Trivial | 0 | Good (with email change locked) | **1** |
| | Backend API `/users/{id}` | Med | +1 subrequest | Good | 2 |
| Hosting | Same Worker + static assets | Low | Assets free | No CORS surface | **1** |
| | Separate Pages origin | Med (CORS) | Same | OK | 2 |
| Realtime | (c) Secret-topic broadcast from DB | Low | ~2 msgs/event | Secret-based | **1 (smallest)** |
| | (b) Private channel + minted ES256 JWT | High | Same + token refresh | RLS-enforced | 2 (upgrade) |
| | (a) Filtered postgres_changes | Low | N×M msgs | None | Reject |

## Adoption risk

| Component | Risk |
|---|---|
| `worker 0.9.0` (2026-11-11) and `web-sys 0.3.107` (2026-10-30) | Actively maintained, but web-sys setter/constructor signatures change between versions. Example: `RsaHashedImportParams::new` now takes only `hash`. Passing a plain `js_sys::Object` for algorithm parameters avoids that churn. |
| `jsonwebtoken 12.0.0` (2026-11-13) | Healthy, but this is a major version with a mandatory backend choice, so breaking changes are frequent. |
| Clerk | Clerk CLI/SDK majors move fast (`clerk-js@6`, `ui@1`). Pin the major in the script URL. |
| Supabase | The signing-keys migration is ongoing, and the legacy JWT secret has no published removal date. Option (c) does not depend on it. |

## Limitations

- CPU time was not benchmarked on the Cloudflare runtime. The WebCrypto runtime path compiles but was not executed against a real Clerk token.
- Apple's ASWebAuthenticationSession and custom-URL-scheme pages did not render through the fetch tool, so the macOS specifics are from memory and marked [UNVERIFIED].
- Not covered: Clerk webhooks for user deletion, and rate limiting on `/link/redeem`. Add basic limiting: codes are 256-bit, so brute force is infeasible, but cap request volume.

## Unresolved questions

1. Does the Clerk Dashboard accept a Google-only configuration with every identifier off, and does `{{user.email_verified}}` resolve in session-token customization? Check this in the dev instance.
2. Do you own a domain for the Clerk production instance? Production is blocked on this.
3. For Realtime, is secret-topic isolation (c) acceptable under your threat model, or do you want RLS-enforced private channels (b) from day one?
4. Can the URL scheme be renamed to a reverse-domain form (for example `com.<you>.whatsup`) to follow RFC 8252 §7.1? It is not mandatory if you use ASWebAuthenticationSession.
