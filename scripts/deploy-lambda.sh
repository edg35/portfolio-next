#!/usr/bin/env bash
# Deploys the tracking Lambda's code, tests it with a read request, and puts
# the previous code back if that fails.
set -euo pipefail

FUNCTION=portfolio-handler
SOURCE="$(cd "$(dirname "$0")/../lambda/portfolio-handler" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

upload() {
  aws lambda update-function-code --function-name "$FUNCTION" --zip-file "fileb://$1" >/dev/null &&
    aws lambda wait function-updated-v2 --function-name "$FUNCTION"
}

works() {
  local error
  error="$(aws lambda invoke --function-name "$FUNCTION" --cli-binary-format raw-in-base64-out \
    --payload '{"httpMethod":"GET"}' --query FunctionError --output text "$WORK/result.json")" || return 1
  [ "$error" = None ] || { echo "Lambda raised an error"; return 1; }
  python3 - "$WORK/result.json" <<'PY'
import json, sys
result = json.load(open(sys.argv[1]))
assert result["statusCode"] == 200, "Lambda returned an error status"
assert isinstance(json.loads(result["body"])["total_views"], int), "Lambda returned no view count"
PY
}

echo "Saving the current code"
url="$(aws lambda get-function --function-name "$FUNCTION" --query Code.Location --output text)"
curl --fail --silent --show-error --max-time 60 --output "$WORK/previous.zip" "$url"

echo "Deploying the new code"
(cd "$SOURCE" && zip -qX "$WORK/new.zip" lambda_function.py)
if upload "$WORK/new.zip" && works; then
  echo "Lambda deployed and working"
  exit 0
fi

echo "::error::The new Lambda failed its test. Restoring the previous code."
if upload "$WORK/previous.zip" && works; then
  echo "Previous code restored"
else
  echo "::error::The previous code could not be confirmed working. Check the Lambda in AWS."
fi
exit 1
