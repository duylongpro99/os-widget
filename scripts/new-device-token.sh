#!/usr/bin/env bash
# Creates a device token for an existing account, for scripts that call the
# device routes (GET /items, GET /events, PATCH and DELETE /items/{id}).
#
# Usage: scripts/new-device-token.sh <email> <name>
#   email  gmail address of the account (the owner's, for the acceptance scripts)
#   name   device name shown in the admin page, 1 to 100 characters
#
# The token is 32 random bytes in base64url without padding, as the Worker
# makes them. It is hashed here with SHA-256; only the hash reaches the
# database, through `supabase db query --linked` reading SQL from a file only
# this user can read. The token is printed once, as the only line on stdout:
# store it at once (for example in the Keychain) and do not paste it anywhere
# that keeps logs. Needs a project linked with `supabase link`.
#
# Remove the device later with:
#   delete from public.devices where token_hash = '<hash printed on stderr>';
set -euo pipefail

usage="usage: $0 <email> <name>"
[[ $# -eq 2 ]] || { echo "$usage" >&2; exit 2; }

# Same rule as the Worker: trimmed, lower-case, a gmail address of at most 254 bytes.
email="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
email="${email#"${email%%[![:space:]]*}"}"
email="${email%"${email##*[![:space:]]}"}"
if [[ ${#email} -gt 254 || ! "$email" =~ ^[a-z0-9._%+-]+@gmail\.com$ ]]; then
  echo "email must be a gmail address, got '$1'" >&2
  exit 2
fi

name="$2"
if [[ -z "$name" || ${#name} -gt 100 || "$name" =~ [[:cntrl:]] || "$name" == *'$'* ]]; then
  echo "name must be 1 to 100 characters, without control characters or '\$'" >&2
  exit 2
fi

for tool in supabase shasum base64 head; do
  command -v "$tool" >/dev/null || { echo "$tool is required" >&2; exit 2; }
done
repo_root="$(cd "$(dirname "$0")/.." && pwd)"

token="$(head -c 32 /dev/urandom | base64 | tr '+/' '-_' | tr -d '=\n')"
[[ "$token" =~ ^[A-Za-z0-9_-]{43}$ ]] || { echo "could not make a token" >&2; exit 1; }
hash="$(printf '%s' "$token" | shasum -a 256 | cut -d' ' -f1)"
[[ "$hash" =~ ^[0-9a-f]{64}$ ]] || { echo "could not hash the token" >&2; exit 1; }

tmp="$(mktemp -d)"
chmod 700 "$tmp"
trap 'rm -rf "$tmp"' EXIT

# Values are SQL literals inside a dollar-quoted block: the email matches the
# rule above, the name has its quotes doubled and cannot contain '$'.
q="'"
sql_name="${name//$q/$q$q}"
(
  umask 077
  cat >"$tmp/insert.sql" <<SQL
do \$new_device\$
declare
  uid uuid;
begin
  select u.id into uid from public.users as u where u.email = '$email';
  if uid is null then
    raise exception 'no account has the email $email' using errcode = 'P0002';
  end if;
  insert into public.devices (user_id, name, token_hash) values (uid, '$sql_name', '$hash');
end;
\$new_device\$;
SQL
)

if ! (cd "$repo_root" && supabase db query --linked -f "$tmp/insert.sql") >"$tmp/out" 2>&1; then
  echo "the device was not created:" >&2
  cat "$tmp/out" >&2
  exit 1
fi

echo "device '$name' added to $email; token hash $hash" >&2
echo "the token follows on stdout, once; store it now" >&2
printf '%s\n' "$token"
