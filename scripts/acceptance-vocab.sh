#!/usr/bin/env bash
# Checks the deployed vocabulary feature against its acceptance criteria.
#
# Usage: CLIENT_TOKEN=... SUPABASE_DB_URL=... \
#          scripts/acceptance-vocab.sh <worker-url> [criterion ...]
#
# Sending is per user: the interval and the on/off switch live on the user's
# row in `users` and change through `user_update_settings`. This script checks
# the owner's row, the account the owner's Mac and CLIENT_TOKEN belong to.
#
# Criteria (both when none is named):
#   4. Changing the owner's interval takes effect without a deploy. Changes the
#      owner's live interval for about 35 minutes and restores it, also when
#      stopped early.
#   5. No vocab item is ever empty: a read-only check on the live vocab items.
#      The old "words run out: stop or rotate" setting is gone. When a user has
#      no word left for the local day, `vocab_tick_user` answers
#      `exhausted_today` and sets `next_check_at` to the next local midnight
#      (supabase/migrations/20261214000000_multi_user.sql). This script does
#      not check that.
#
# Environment:
#   CLIENT_TOKEN     criterion 4 (reads GET /events): a device token of the owner,
#                    from scripts/new-device-token.sh
#   SUPABASE_DB_URL  connection URI of the project (user, password, host, port, db);
#                    needed by 4 and 5
#
# Items enter a pack only through `os-widget pack import`; its acceptance is
# checked apart, not by this script. Prints PASS or FAIL per criterion and
# exits 1 if any failed.
# The token and the database password are never printed: curl reads the token
# from a header file only this user can read, and psql gets the connection
# through its environment, never on the command line.
set -euo pipefail

usage="usage: CLIENT_TOKEN=... SUPABASE_DB_URL=... $0 <worker-url> [4] [5]"
url="${1:?$usage}"
url="${url%/}"
shift
criteria=("$@")
[[ ${#criteria[@]} -gt 0 ]] || criteria=(4 5)
for c in "${criteria[@]}"; do
  [[ "$c" =~ ^[45]$ ]] || { echo "unknown criterion '$c'; $usage" >&2; exit 2; }
done
wants() { local c; for c in "${criteria[@]}"; do [[ "$c" == "$1" ]] && return 0; done; return 1; }

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }
if wants 4; then : "${CLIENT_TOKEN:?CLIENT_TOKEN must be set for criterion 4}"; fi
if [[ -n "${SUPABASE_DB_URL:-}" ]]; then command -v psql >/dev/null || { echo "psql is required" >&2; exit 2; }; fi

tmp="$(mktemp -d)"
chmod 700 "$tmp"
failures=0
restore_sql=""

cleanup() {
  if [[ -n "$restore_sql" ]]; then
    if sql "$restore_sql" >/dev/null; then
      echo "restored: the owner's interval"
    else
      echo "RESTORE FAILED: run this on the project: $restore_sql" >&2
    fi
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT

if [[ -n "${CLIENT_TOKEN:-}" ]]; then
  (umask 077; printf 'Authorization: Bearer %s\n' "$CLIENT_TOKEN" >"$tmp/client")
fi

pass() { echo "PASS $1"; }
fail() { echo "FAIL $1: $2"; failures=$((failures + 1)); }

# Splits SUPABASE_DB_URL into libpq environment variables, so psql never gets
# the password as an argument other processes could list.
pg_env=()
if [[ -n "${SUPABASE_DB_URL:-}" ]]; then
  re='^postgres(ql)?://([^:@/]+)(:([^@/]*))?@([^:/?]+)(:([0-9]+))?/([^?]+)(\?(.*))?$'
  [[ "$SUPABASE_DB_URL" =~ $re ]] || { echo "SUPABASE_DB_URL is not a Postgres URI with user, password, host, port and database" >&2; exit 2; }
  # Percent-decoding only, as libpq does: a "+" stays a "+", and a literal
  # backslash is escaped so printf does not read it as an escape sequence.
  decode() { local s="${1//\\/\\\\}"; printf '%b' "${s//%/\\x}"; }
  pg_env=(PGUSER="$(decode "${BASH_REMATCH[2]}")" PGPASSWORD="$(decode "${BASH_REMATCH[4]}")"
    PGHOST="${BASH_REMATCH[5]}" PGPORT="${BASH_REMATCH[7]:-5432}" PGDATABASE="$(decode "${BASH_REMATCH[8]}")"
    PGSSLMODE=require PGCONNECT_TIMEOUT=15)
fi
have_db() { [[ ${#pg_env[@]} -gt 0 ]]; }

# sql QUERY: runs QUERY on the project and prints unaligned, tuples-only rows.
sql() { env "${pg_env[@]}" psql -X -q -At -v ON_ERROR_STOP=1 -c "$1"; }

# set_owner_interval MINUTES: the SQL that sets the owner's interval (5 to 1440).
set_owner_interval() {
  printf '%s' "select public.user_update_settings(u.id, jsonb_build_object('interval_minutes', $1)) from public.users as u where u.is_owner"
}

# events_since SEQ: every event after SEQ as one JSON array, following pages of 100.
events_since() {
  local since="$1" page all='[]' n code
  while :; do
    code=$(curl -s -o "$tmp/out" -w '%{http_code}' -H @"$tmp/client" "$url/events?since=$since") || code=000
    [[ "$code" == 200 ]] || { echo "GET /events -> $code" >&2; return 1; }
    page=$(cat "$tmp/out")
    n=$(jq 'length' <<<"$page")
    all=$(jq -c --argjson p "$page" '. + $p' <<<"$all")
    [[ "$n" -lt 100 ]] && break
    since=$(jq '.[-1].seq' <<<"$page")
  done
  echo "$all"
}

# wait_for SECONDS: waits until SECONDS of wall-clock time have passed. A plain
# sleep stops counting while the Mac sleeps, which can leave the live setting
# changed for hours; this ends on time as soon as the machine wakes.
wait_for() {
  local end=$(($(date +%s) + $1))
  while (($(date +%s) < end)); do sleep 10; done
}

latest_seq() {
  local code
  code=$(curl -s -o "$tmp/out" -w '%{http_code}' -H @"$tmp/client" "$url/items") || code=000
  [[ "$code" == 200 ]] || { echo "GET /items -> $code" >&2; return 1; }
  jq '.seq' "$tmp/out"
}

# vocab_sends SEQ: creation times (epoch seconds) of vocab-cron items created after SEQ.
vocab_sends() {
  events_since "$1" | jq -r '.[] | select(.type == "item.created" and .item.source == "vocab-cron")
    | .created_at | sub("\\.[0-9]+"; "") | sub("(\\+00:00|\\+00|Z)$"; "Z") | fromdateiso8601'
}

echo "vocab acceptance against $url, criteria ${criteria[*]}"

# 4. Changing the interval takes effect at the next cron runs, without a deploy.
if wants 4; then
  if ! have_db; then
    fail "4 interval change" "needs SUPABASE_DB_URL to change the owner's interval"
  else
    row=$(sql "select u.interval_minutes, u.vocab_enabled,
                      exists (select 1 from public.user_packs as p where p.user_id = u.id and p.enabled)
               from public.users as u where u.is_owner")
    IFS='|' read -r old enabled has_pack <<<"$row"
    [[ "$old" =~ ^[0-9]+$ ]] || { echo "the owner's interval_minutes is '$old', expected a number (is the owner row there?)" >&2; exit 1; }
    [[ "$enabled" == t && "$has_pack" == t ]] || {
      echo "the owner must have sending on and at least one enabled pack (vocab_enabled=$enabled, enabled pack=$has_pack)" >&2
      exit 1
    }
    restore_sql="$(set_owner_interval "$old")"
    echo "the owner's interval was $old; setting 5 and watching GET /events for 15 minutes"
    s5=$(latest_seq)
    sql "$(set_owner_interval 5)" >/dev/null
    wait_for 900
    sends5=()
    while read -r t; do sends5+=("$t"); done < <(vocab_sends "$s5")
    ok5=n
    for ((i = 1; i < ${#sends5[@]}; i++)); do
      gap=$((sends5[i] - sends5[i - 1]))
      ((gap >= 240 && gap <= 420)) && ok5=y
    done
    echo "setting 15 and watching GET /events for 20 minutes"
    s15=$(latest_seq)
    sql "$(set_owner_interval 15)" >/dev/null
    wait_for 1200
    sends15=()
    while read -r t; do sends15+=("$t"); done < <(vocab_sends "$s15")
    sql "$restore_sql" >/dev/null && restore_sql="" && echo "restored the owner's interval to $old"
    # The first send after switching to 15 is measured from the last send at 5.
    ok15=n
    gaps15=()
    if [[ ${#sends15[@]} -ge 1 && ${#sends5[@]} -ge 1 ]]; then
      chain=("${sends5[${#sends5[@]} - 1]}" "${sends15[@]}")
      ok15=y
      for ((i = 1; i < ${#chain[@]}; i++)); do
        gap=$((chain[i] - chain[i - 1]))
        gaps15+=("${gap}s")
        ((gap >= 840)) || ok15=n
      done
    fi
    detail="interval 5: ${#sends5[@]} vocab items in 15 min; interval 15: ${#sends15[@]} in 20 min, gaps ${gaps15[*]+"${gaps15[*]}"}"
    if [[ "$ok5$ok15" == yy ]]; then
      pass "4 interval change without deploy: $detail"
    else
      fail "4 interval change" "$detail (want two sends about 5 min apart, then gaps of at least 14 min)"
    fi
  fi
fi

# 5. No vocab item is empty. Read only.
if wants 5; then
  if ! have_db; then
    fail "5 no empty vocab item" "needs SUPABASE_DB_URL"
  else
    empty=$(sql "select count(*) from public.items where source = 'vocab-cron'
                 and (coalesce(btrim(title), '') = '' or coalesce(btrim(body ->> 'word'), '') = ''
                      or jsonb_typeof(body -> 'meanings') is distinct from 'array')") || empty="?"
    if [[ "$empty" == 0 ]]; then
      pass "5 no empty vocab item: every vocab-cron item has a word and meanings"
    else
      fail "5 no empty vocab item" "vocab-cron items without a word or meanings: $empty"
    fi
  fi
fi

echo "checks failed: $failures"
[[ "$failures" -eq 0 ]]
