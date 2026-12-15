# Deploy report: pack marketplace (2026-12-14)

Everything is live. Live checking and acceptance are the owner's.

## Backup

Skipped by owner decision ("no need backup database", 2026-12-14). Rollback relies on the down scripts.

## Counts before the migration

| items | events | max(events.seq) | pack_words | pack_words with sent_at | published packs |
|---|---|---|---|---|---|
| 48 | 1203 | 1517 | 58 | 54 | 1 |

## Steps

1. `supabase migration list --linked`: no remote-only version; `db push --dry-run` listed only
   `20261214000000_multi_user.sql`. Pushed.
2. `owner_bind(<owner gmail>)`; the owner Mac's Keychain token hashed locally (`shasum -a 256`, never printed)
   and inserted as the owner device "Mac của chủ dự án".
3. `SUPABASE_PUBLISHABLE_KEY` (the project's publishable key) and `WEB_ORIGIN =
   https://os-widget.longdaobk17.workers.dev` set in `wrangler.toml`; `npx wrangler deploy` with the `web/`
   assets.
4. Contract migration `20261214000100_contract_items.sql` committed separately, dry-run listed only it, pushed.
   `items` now has only the unique `items_user_id_dedupe_key_key`.
5. New app built (Release) and installed in `/Applications/What's up.app`; signature verified, one widget
   plug-in. The previous app was copied to a temporary folder by the install script.
6. `npx wrangler secret delete CLIENT_TOKEN`; remaining secrets `PUBLISH_TOKEN`, `SUPABASE_SERVICE_ROLE_KEY`.

## Checks after the deploy

- Owner device: `GET /me` 200 with the owner's email, a signal topic and the publishable key; `GET /items` 200,
  also after the secret was deleted.
- No credential: `GET /me` and `GET /api/store` 401; `/login` page 200; `POST /api/login` with a wrong code 400
  `invalid_code`.
- The installed app called `GET /me` and set the owner's timezone to `Asia/Ho_Chi_Minh` through `PATCH /me`.
- The per-user cron sent cards after the migration: 2 new items in 20 minutes, `user_word_state` holds 55 sent
  words (54 seeded from `sent_at` plus one new), owner `last_sent_at` updated.

## Counts after

| items | user_word_state sent | devices |
|---|---|---|
| 50 | 55 | 1 |

## Script token and docs

- `scripts/new-device-token.sh <owner gmail> "Scripts"` run against the live project: device "Scripts" created,
  token stored in the Keychain item `os-widget-client-token` (account `os-widget`, updated in place), `GET /me`
  with it answers 200. Devices now: "Mac của chủ dự án", "Scripts".
- PRD, roadmap (stage 7: "Đã triển khai, chờ chủ dự án nghiệm thu"), architecture and setup guide updated;
  `acceptance-vocab.sh` and `acceptance-server.sh` ported to the per-user schema.

## Follow-ups (2026-12-15)

Owner decisions after the deploy: an account whose last Mac was unlinked keeps its gmail and can be linked again;
"Theo máy" stays the default translation; "Đã thuộc ✓" survives an app relaunch.

- `20261215000000_relink_deviceless_account.sql` pushed: `account_register` attaches a new Mac without a code
  when the account has no Mac left. Checked locally (attach after unlink, `email_taken`/`invalid_code` while a
  Mac remains, down script restores the old rule) and live (definition replaced, grants kept, owner email still
  answers 409). The previous definition was saved before the push.
- `store.json` gains the optional `known_item_ids`; done marks load on launch and are dropped with their item.
  Checked with a scratch program against `ItemStore`; Release app rebuilt and installed.
