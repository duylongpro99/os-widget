---
phase: 9
title: "Clerk production instance (operator-gated)"
status: pending
priority: P3
effort: "3h"
dependencies: [8]
---

# Phase 9: Clerk production instance (operator-gated)

## Goal

Move sign-in from the Clerk development instance (100-user cap, shared Google credentials, `accounts.dev`) to a
production instance on a domain the operator owns. This phase may stay pending until the operator has a domain;
nothing else in the plan waits for it.

## Gate

Start only when the operator confirms an owned domain on Cloudflare DNS. Without it the phase stays `pending`
and the plan is otherwise complete.

## Context

- Production requires an owned domain, DNS records, and own Google OAuth credentials; `workers.dev` cannot host
  production keys; the Clerk CNAME must be "DNS only" (research §2).
- Worker vars from phase 7: `WEB_ORIGIN`, `CLERK_ISSUER`, `CLERK_KID`, `CLERK_PEM_PUBLIC_KEY`;
  `web/assets/config.js` holds the publishable key and Frontend API URL.
- The macOS app builds the link URL from its configured Worker URL (phase 5), so users change the Worker URL in
  Settings once.

## Files

- Modify: `crates/worker/wrangler.toml` (custom domain route, vars)
- Modify: `web/assets/config.js`
- Modify: `docs/setup-guide.md` (production section), `docs/architecture.md` §7 if anything differs
- Create: `plans/261202-1503-multi-user-web-app/reports/production.md`

## Tasks & Steps

1. [ ] **[operator]** Add the custom domain to the Worker (Workers → Custom Domains), e.g. `whatsup.<domain>`.
2. [ ] **[operator]** Create the Clerk production instance (clone settings from dev: Google only, email change
   off, the same session-token claims); add the Clerk DNS records with proxy off; wait for verification.
3. [ ] **[operator]** Google Cloud: OAuth client (web), consent screen with openid/email/profile, publishing
   status "In production"; paste client id and secret into Clerk; set the subdomain allowlist.
4. [ ] <!-- Updated: Red Team 2026-12-02 - operator owner binding -->
   Update vars and `config.js` to production values; deploy; owner signs in (creates a plain row with the new
   `sub`). **[operator]** via the stdin SQL pattern: `update users set clerk_user_id = null where is_owner;
   select owner_bind('<new sub>');` in one transaction. Devices keep working because device tokens do not
   depend on Clerk.
5. [ ] Other users sign in again; their dev-instance rows stay unbound to new ids. Decide with the operator:
   re-bind by email in SQL or let them start fresh (rows can be deleted).
6. [ ] Each Mac changes the Worker URL to the custom domain (device token unchanged).
7. [ ] Re-run AC1 and AC2 from phase 8 on the production domain.

## Verification

- `reports/production.md`: domain, DNS check passed, AC1/AC2 results.

## Risk Assessment

| Risk | Signal | Response |
|---|---|---|
| New Clerk user ids orphan existing rows | users see default settings | Owner: step 4. Others: step 5 SQL re-binding by email, run once with the operator. |
| Proxied Clerk CNAME | Clerk DNS check fails | Set the record to "DNS only". |
| Google consent screen needs verification | warning screen | Only basic scopes; submit if Google asks. |

## Rollback

Point vars and `config.js` back at the development instance and redeploy; device tokens are unaffected.
