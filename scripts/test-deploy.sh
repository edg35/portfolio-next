#!/usr/bin/env bash
# Tests the deploy scripts with fake `aws` and `curl` commands. Never contacts AWS.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
FAKE="$(mktemp -d)"
trap 'rm -rf "$FAKE"' EXIT
export FAKE LOG="$FAKE/log" AMPLIFY_APP_ID=app GITHUB_SHA=abc POLL_SECONDS=0

cat >"$FAKE/curl" <<'SH'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do [ "$1" = --output ] && echo previous >"$2"; shift; done
SH
cat >"$FAKE/aws" <<'SH'
#!/usr/bin/env bash
case "$1 $2" in
  "lambda get-function") echo https://example.invalid/code ;;
  "lambda update-function-code")
    for a in "$@"; do case "$a" in fileb://*) basename "$a" >>"$LOG"; basename "$a" >"$FAKE/live" ;; esac; done ;;
  "lambda wait") ;;
  "lambda invoke")
    out="${*: -1}"
    if [ "$(cat "$FAKE/live")" = new.zip ] && [ "$MODE" = crash ]; then echo Unhandled; echo '{}' >"$out"
    elif [ "$(cat "$FAKE/live")" = new.zip ] && [ "$MODE" = bad-status ]; then echo None; echo '{"statusCode":500,"body":"{}"}' >"$out"
    else echo None; echo '{"statusCode":200,"body":"{\"total_views\": 3}"}' >"$out"; fi ;;
  "amplify start-job") echo 7 ;;
  "amplify get-job")
    n=$(($(cat "$FAKE/polls" 2>/dev/null || echo 0) + 1)); echo "$n" >"$FAKE/polls"
    [ "$n" -lt 3 ] && echo RUNNING || echo "$MODE" ;;
  *) echo "unexpected: $*" >&2; exit 99 ;;
esac
SH
chmod +x "$FAKE/aws" "$FAKE/curl"

failures=0
check() { # name, script, mode, expected exit code, expected uploads
  rm -f "$LOG" "$FAKE/polls"; touch "$LOG"
  output="$(MODE="$3" PATH="$FAKE:$PATH" bash "$HERE/$2" 2>&1)"; code=$?
  uploads="$(paste -sd, "$LOG")"
  if [ "$code" = "$4" ] && [ "$uploads" = "$5" ]; then echo "ok   $1"
  else echo "FAIL $1 (exit $code, uploads '$uploads')"; echo "$output"; failures=1; fi
}

check "good Lambda is kept" deploy-lambda.sh good 0 new.zip
check "crashing Lambda is rolled back" deploy-lambda.sh crash 1 new.zip,previous.zip
check "Lambda returning an error is rolled back" deploy-lambda.sh bad-status 1 new.zip,previous.zip
check "successful site build passes" deploy-site.sh SUCCEED 0 ""
check "failed site build fails the deploy" deploy-site.sh FAILED 1 ""
exit "$failures"
