---
title: "Pack marketplace: phases 1–6 built"
date: 2026-12-13
summary: Multi-user web app phases 1–6 implemented and build-verified; deploy waits for the owner
---

# Pack marketplace: phases 1–6 built

## What happened
Implemented phases 1–6 of `plans/261202-1503-multi-user-web-app`: design kit marketplace screens (owner-approved
2026-12-13), migration `20261214000000_multi_user.sql` with down script, Worker credentials/accounts/sessions/
marketplace API, static `web/` pages, Mac account linking with web sign-in code, translations and "Đã thuộc".
All build gates pass (supabase db reset + down/re-apply, wasm build and worker-build, xcodebuild). A conformance
walk of the web pages ran on a local Worker and Supabase (axe: 0 AA violations, no horizontal scroll at 360 px).

## Integration fixes
- Design vs API drift: one `invalid_code` for wrong/expired/used-up codes (no email enumeration);
  `store_counts()` for counts by kind; `user_words` rows carry `gloss`.
- Code review: `user_mark_known` now requires pack ownership (paid-pack glosses leaked through the known list);
  `vocab_tick` skips users with no enabled pack (fake sign-ups could fill the 50-user batch); whole-number
  floats cast through numeric.
- Kit bugs found while building the web pages (banner button label, colour literals, Reduce Motion tick) were
  fixed in both `web/` and the prototype.

## Decisions (owner)
Timezone follows the user's device (Mac `PATCH /me`, web PATCHes from the browser); a 401 deletes the Mac token;
no unlink confirmation; unlinking a Mac ends the account's web sessions.

## Known gaps
Existing pgTAP, worker unit and Swift tests broken by the change are listed in the phase reports, not fixed
(owner tests and accepts). Local Supabase only starts with services excluded and health checks skipped.

## Next steps
Phase 7 (backup, push migration, bind owner, owner device from old token, deploy Worker with `WEB_ORIGIN`,
contract migration, delete `CLIENT_TOKEN`, docs) after the owner's go-ahead.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
