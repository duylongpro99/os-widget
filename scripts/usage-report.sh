#!/usr/bin/env bash
# Reads one day of free-plan usage: the os-widget Worker from the Cloudflare GraphQL Analytics API and
# the project database from Supabase, then prints a summary line against the limits.
#
# Usage:
#   scripts/usage-report.sh [YYYY-MM-DD]          # a UTC day, default yesterday
#   scripts/usage-report.sh --input <file.json>   # a saved GraphQL response; no network, no database
#   scripts/usage-report.sh --self-check          # runs --input on scripts/testdata/usage-*.json
#
# Secrets (never printed, never on a command line; each env var wins over Keychain):
#   CLOUDFLARE_API_TOKEN   Keychain service os-widget-usage, account cloudflare-api-token
#                          (an API token with Account Analytics: Read)
#   CLOUDFLARE_ACCOUNT_ID  optional; Keychain service os-widget-usage, account cloudflare-account-id.
#                          When neither exists it is read through GraphQL with the token, and the
#                          token must see exactly one account.
#   SUPABASE_DB_URL        Keychain service os-widget-supabase-db, account postgres
#                          (read-only session). The item may hold a Postgres URI or just the
#                          password; a bare password uses SUPABASE_DB_HOST / SUPABASE_DB_USER, default
#                          the project's session pooler.
# Other: WORKER_NAME (default os-widget), DB_LIMIT_BYTES (default 524288000, the free plan's database size).
#
# Worker numbers: worker_requests counts fetch invocations, cron_runs counts cron ones; the daily
# limit of 100000 is compared with their sum. cpu_p99_ms is the largest p99 over the invocation groups.
# Realtime messages, peak connections and egress are not in these sources: copy them from the project's
# Usage page into the report table.
#
# The last line is the summary:
#   usage date=<d> worker_requests=<n> worker_errors=<n> cpu_p99_ms=<n> exceeded_cpu=<n> cron_runs=<n> db_bytes=<n|na> events_today=<n|na> verdict=<OK|WARN|FAIL>
# FAIL: exceeded_cpu > 0, or requests or database size over the limit. WARN: requests or database size
# over 50% of the limit, errors > 0, other non-success statuses, or cpu_p99_ms at or above the 10 ms
# limit (cold isolates reach it without being cut off; exceeded_cpu is the real signal).
#
# Expected output for scripts/testdata/usage-ok.json (a day: 346 requests, 288 cron runs):
#   status success: 634
#   event cron: requests 288, cpu p50 9 ms, p99 9.9 ms
#   event fetch: requests 346, cpu p50 2.5 ms, p99 7.9 ms
#   usage date=input worker_requests=346 worker_errors=0 cpu_p99_ms=9.9 exceeded_cpu=0 cron_runs=288 db_bytes=na events_today=na verdict=OK
# usage-warn.json (cold starts above 10 ms): verdict=WARN, usage-fail.json (exceededCpu rows): verdict=FAIL.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
worker="${WORKER_NAME:-os-widget}"
req_limit=100000
db_limit="${DB_LIMIT_BYTES:-524288000}"
cpu_limit_ms=10

command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }

# summarize FILE DATE DB_BYTES EVENTS: prints the detail lines and the summary line for one GraphQL
# response; exit code 0 for OK and WARN, 1 for FAIL.
summarize() {
  local file="$1" date="$2" db_bytes="$3" events="$4" missing
  if jq -e '(.errors // []) | length > 0' "$file" >/dev/null; then
    echo "Cloudflare returned errors:" >&2
    jq -r '.errors[] | "  " + (.message // "unknown")' "$file" >&2
    return 2
  fi
  missing=$(jq -r '
    (.data.viewer.accounts[0].workersInvocationsAdaptive // null) as $rows
    | if $rows == null then "data.viewer.accounts[0].workersInvocationsAdaptive"
      else ([$rows[] | (if .sum.requests == null then "sum.requests" else empty end),
                       (if .sum.errors == null then "sum.errors" else empty end),
                       (if .quantiles.cpuTimeP99 == null then "quantiles.cpuTimeP99" else empty end),
                       (if .dimensions.status == null then "dimensions.status" else empty end),
                       (if .dimensions.eventType == null then "dimensions.eventType" else empty end)]
            | unique | join(", ")) end' "$file")
  if [[ -n "$missing" ]]; then
    echo "the Cloudflare response lacks field(s): $missing" >&2
    return 2
  fi
  jq -r --arg date "$date" --arg dbb "$db_bytes" --arg ev "$events" \
    --argjson rl "$req_limit" --argjson dl "$db_limit" --argjson cpul "$cpu_limit_ms" '
    .data.viewer.accounts[0].workersInvocationsAdaptive as $r
    | ([$r[] | select((.dimensions.eventType | IN("cron","scheduled") | not)) | .sum.requests] | add // 0) as $req
    | ([$r[] | select((.dimensions.eventType | IN("cron","scheduled"))) | .sum.requests] | add // 0) as $cron
    | ([$r[] | .sum.errors] | add // 0) as $err
    | ([$r[] | select(.dimensions.status == "exceededCpu") | .sum.requests] | add // 0) as $exc
    | ([$r[] | select(.dimensions.status != "success" and .dimensions.status != "exceededCpu") | .sum.requests] | add // 0) as $other
    | ([$r[] | .quantiles.cpuTimeP99 / 1000] | max // 0) as $p99
    | ($req + $cron) as $total
    | (if $dbb == "na" then 0 else ($dbb | tonumber) end) as $db
    | (if $exc > 0 or $total > $rl or $db > $dl then "FAIL"
       elif $total * 2 > $rl or $db * 2 > $dl or $err > 0 or $other > 0 or $p99 >= $cpul then "WARN"
       else "OK" end) as $verdict
    | ($r | group_by(.dimensions.status) | .[]
        | "status \(.[0].dimensions.status): \([.[].sum.requests] | add)"),
      ($r | group_by(.dimensions.eventType) | .[]
        | "event \(.[0].dimensions.eventType): requests \([.[].sum.requests] | add), cpu p50 \(([.[].quantiles.cpuTimeP50] | max) / 1000 | .*10 | round / 10) ms, p99 \(([.[].quantiles.cpuTimeP99] | max) / 1000 | .*10 | round / 10) ms"),
      "usage date=\($date) worker_requests=\($req) worker_errors=\($err) cpu_p99_ms=\($p99 | .*10 | round / 10) exceeded_cpu=\($exc) cron_runs=\($cron) db_bytes=\($dbb) events_today=\($ev) verdict=\($verdict)"
    ' "$file"
}

# is_fail LINE: returns 1 when the summary line says FAIL.
is_fail() { [[ "$1" != *"verdict=FAIL" ]]; }

run_input() {
  local f="$1" out tmp
  tmp="$(mktemp -d)"
  cp "$f" "$tmp/in.json"
  out="$(summarize "$tmp/in.json" input na na)" || { rm -rf "$tmp"; return 2; }
  rm -rf "$tmp"
  echo "$out"
  is_fail "$(tail -n 1 <<<"$out")"
}

if [[ "${1:-}" == "--self-check" ]]; then
  bad=0
  for want in ok:OK warn:WARN fail:FAIL; do
    f="$repo_root/scripts/testdata/usage-${want%%:*}.json"
    got="$(run_input "$f" | tail -n 1 | sed -E 's/.*verdict=//')" || true
    if [[ "$got" == "${want##*:}" ]]; then echo "PASS $(basename "$f") verdict=$got"; else echo "FAIL $(basename "$f"): want ${want##*:}, got '$got'"; bad=1; fi
  done
  exit "$bad"
fi

if [[ "${1:-}" == "--input" ]]; then
  [[ -f "${2:-}" ]] || { echo "usage: $0 --input <file.json>" >&2; exit 2; }
  run_input "$2"
  exit $?
fi

date="${1:-$(date -u -v-1d +%F 2>/dev/null || date -u -d yesterday +%F)}"
[[ "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo "usage: $0 [YYYY-MM-DD | --input <file.json> | --self-check]" >&2; exit 2; }
next="$(date -u -j -v+1d -f %F "$date" +%F 2>/dev/null || date -u -d "$date +1 day" +%F)"

keychain() { security find-generic-password -s "$1" -a "$2" -w 2>/dev/null || true; }
CLOUDFLARE_API_TOKEN="${CLOUDFLARE_API_TOKEN:-$(keychain os-widget-usage cloudflare-api-token)}"
CLOUDFLARE_ACCOUNT_ID="${CLOUDFLARE_ACCOUNT_ID:-$(keychain os-widget-usage cloudflare-account-id)}"
SUPABASE_DB_URL="${SUPABASE_DB_URL:-$(keychain os-widget-supabase-db postgres)}"
: "${SUPABASE_DB_URL:?no database URL: set SUPABASE_DB_URL or add Keychain service os-widget-supabase-db, account postgres}"
command -v psql >/dev/null || { echo "psql is required" >&2; exit 2; }

tmp="$(mktemp -d)"
chmod 700 "$tmp"
trap 'rm -rf "$tmp"' EXIT

# Supabase first. The password reaches psql through libpq environment variables, never as an argument.
re='^postgres(ql)?://([^:@/]+)(:([^@/]*))?@([^:/?]+)(:([0-9]+))?/([^?]+)(\?(.*))?$'
decode() { local s="${1//\\/\\\\}"; printf '%b' "${s//%/\\x}"; }
if [[ "$SUPABASE_DB_URL" =~ $re ]]; then
  pg_env=(PGUSER="$(decode "${BASH_REMATCH[2]}")" PGPASSWORD="$(decode "${BASH_REMATCH[4]}")"
    PGHOST="${BASH_REMATCH[5]}" PGPORT="${BASH_REMATCH[7]:-5432}" PGDATABASE="$(decode "${BASH_REMATCH[8]}")")
else
  # A bare value is the database password; the session pooler of the project is the default host.
  pg_env=(PGUSER="${SUPABASE_DB_USER:-postgres.gykrhmpliphrcpiryzuq}" PGPASSWORD="$SUPABASE_DB_URL"
    PGHOST="${SUPABASE_DB_HOST:-aws-0-ap-southeast-1.pooler.supabase.com}" PGPORT=5432 PGDATABASE=postgres)
fi
pg_env+=(PGSSLMODE=require PGCONNECT_TIMEOUT=15 PGOPTIONS="-c default_transaction_read_only=on")
unset SUPABASE_DB_URL
# The password is exported inside a subshell, not passed as an `env VAR=value` argument, so it never
# appears in a process listing. A database failure must not hide the Cloudflare numbers: it is reported,
# the figures become na, and the script still ends with a nonzero exit code.
db_bytes=na events_today=na db_failed=0
if row="$(export "${pg_env[@]}"; psql -X -q -At -F ' ' -v ON_ERROR_STOP=1 -c "
  select pg_database_size(current_database()),
         (select count(*) from public.items),
         (select count(*) from public.events),
         (select count(*) from public.pack_words),
         (select count(*) from public.pack_word_translations),
         (select count(*) from public.events where created_at >= '$date'::timestamptz and created_at < '$next'::timestamptz)")"; then
  read -r db_bytes items_n events_n words_n translations_n events_today <<<"$row"
  echo "database: $db_bytes bytes (limit $db_limit); rows items=$items_n events=$events_n pack_words=$words_n pack_word_translations=$translations_n; events on $date: $events_today"
else
  db_failed=1
  echo "database query failed; the database figures are na" >&2
fi
[[ -n "$CLOUDFLARE_API_TOKEN" ]] || { echo "no Cloudflare token: set CLOUDFLARE_API_TOKEN or add Keychain service os-widget-usage, account cloudflare-api-token" >&2; exit 2; }

# The token goes to curl through a header file only this user can read.
(umask 077
  printf 'Authorization: Bearer %s\n' "$CLOUDFLARE_API_TOKEN" >"$tmp/hdr"
  printf 'Content-Type: application/json\n' >>"$tmp/hdr")
if [[ -z "$CLOUDFLARE_ACCOUNT_ID" ]]; then
  # An Account Analytics token cannot list accounts over the REST API, but GraphQL lists the ones it reads.
  echo '{"query":"{viewer{accounts{accountTag}}}"}' >"$tmp/acct-body"
  code=$(curl -s -o "$tmp/accounts.json" -w '%{http_code}' -X POST -H @"$tmp/hdr" --data @"$tmp/acct-body" \
    https://api.cloudflare.com/client/v4/graphql) || code=000
  [[ "$code" == 200 ]] || { echo "Cloudflare GraphQL (account lookup) returned HTTP $code; check the token" >&2; exit 1; }
  n_accounts=$(jq '.data.viewer.accounts | length' "$tmp/accounts.json" 2>/dev/null || echo 0)
  [[ "$n_accounts" == 1 ]] || { echo "the token reads $n_accounts Cloudflare accounts, expected exactly 1: set CLOUDFLARE_ACCOUNT_ID" >&2; exit 1; }
  CLOUDFLARE_ACCOUNT_ID=$(jq -r '.data.viewer.accounts[0].accountTag' "$tmp/accounts.json")
fi
(umask 077
  jq -cn --arg acct "$CLOUDFLARE_ACCOUNT_ID" --arg script "$worker" --arg s "${date}T00:00:00Z" --arg e "${next}T00:00:00Z" '
    {query: "query($acct:String!,$script:String!,$s:Time!,$e:Time!){viewer{accounts(filter:{accountTag:$acct}){workersInvocationsAdaptive(limit:1000,filter:{scriptName:$script,datetime_geq:$s,datetime_lt:$e}){sum{requests errors} quantiles{cpuTimeP50 cpuTimeP99} dimensions{status eventType}}}}}",
     variables: {acct:$acct, script:$script, s:$s, e:$e}}' >"$tmp/body")
code=$(curl -s -o "$tmp/resp.json" -w '%{http_code}' -X POST -H @"$tmp/hdr" --data @"$tmp/body" \
  https://api.cloudflare.com/client/v4/graphql) || code=000
[[ "$code" == 200 ]] || { echo "Cloudflare GraphQL returned HTTP $code" >&2; exit 1; }

rc=0
out="$(summarize "$tmp/resp.json" "$date" "$db_bytes" "$events_today")" || rc=$?
[[ "$rc" -le 1 ]] || exit "$rc"
echo "$out"
is_fail "$(tail -n 1 <<<"$out")" || exit 1
[[ "$db_failed" == 0 ]] || exit 2
