#!/usr/bin/env bash
# One-time AWS and GitHub setup for automated deploys. Run by hand, in order:
#
#   scripts/setup-aws.sh prepare          before merging the pipeline
#   scripts/setup-aws.sh protect-branch   once the pull request's checks have run
#   scripts/setup-aws.sh require-signing  after the merged site has deployed
#
# Needs a non-root admin AWS sign-in (AWS_PROFILE) and the gh CLI.
# Old settings are saved to .aws-backup/ before anything changes.
set -euo pipefail

export AWS_REGION=us-east-2 AWS_PAGER=""
REPO=edg35/portfolio-next
SITE=https://www.ethandgreen.com
FUNCTION=portfolio-handler
TABLE=eg-portfolio-visits
STAGE=default
BRANCH=main
GITHUB_OIDC=token.actions.githubusercontent.com

cd "$(dirname "$0")/.."

load_context() {
  local arn
  arn="$(aws sts get-caller-identity --query Arn --output text)"
  case "$arn" in *:root) echo "Refusing to run as the root user. Sign in as an IAM admin."; exit 1 ;; esac
  ACCOUNT="$(aws sts get-caller-identity --query Account --output text)"
  APP="$(aws amplify list-apps --query "apps[?name=='portfolio-next'].appId | [0]" --output text)"
  API="$(aws apigatewayv2 get-apis --query "Items[?Name=='portfolio-handler-API'].ApiId | [0]" --output text)"
  ROUTE="$(aws apigatewayv2 get-routes --api-id "$API" --query "Items[?RouteKey=='ANY /$FUNCTION'].RouteId | [0]" --output text)"
  API_URL="https://$API.execute-api.$AWS_REGION.amazonaws.com/$STAGE/$FUNCTION"
  for value in "$APP" "$API" "$ROUTE"; do
    [ "$value" != None ] || { echo "Could not find the Amplify app, API or route."; exit 1; }
  done
  echo "Signed in as $arn"
}

backup() {
  local dir
  dir=".aws-backup/$(date +%Y%m%d-%H%M%S)-$1"
  mkdir -p "$dir"
  aws lambda get-function-configuration --function-name "$FUNCTION" --query '{Role:Role,MemorySize:MemorySize,Timeout:Timeout}' >"$dir/lambda.json"
  aws apigatewayv2 get-api --api-id "$API" >"$dir/api.json"
  aws apigatewayv2 get-stage --api-id "$API" --stage-name "$STAGE" >"$dir/api-stage.json"
  aws apigatewayv2 get-route --api-id "$API" --route-id "$ROUTE" >"$dir/api-route.json"
  aws amplify get-branch --app-id "$APP" --branch-name "$BRANCH" >"$dir/amplify-branch.json"
  aws dynamodb describe-table --table-name "$TABLE" >"$dir/table.json"
  echo "Old settings saved to $dir"
}

# role name, trust policy, permissions policy
put_role() {
  if aws iam get-role --role-name "$1" >/dev/null 2>&1; then
    aws iam update-assume-role-policy --role-name "$1" --policy-document "$2"
  else
    aws iam create-role --role-name "$1" --assume-role-policy-document "$2" >/dev/null
  fi
  aws iam put-role-policy --role-name "$1" --policy-name access --policy-document "$3"
  echo "Role ready: $1"
}

service_trust() {
  echo "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"Service\":\"$1\"},\"Action\":\"sts:AssumeRole\"}]}"
}

prepare() {
  load_context
  backup prepare
  local function_arn="arn:aws:lambda:$AWS_REGION:$ACCOUNT:function:$FUNCTION"
  local branch_arn="arn:aws:amplify:$AWS_REGION:$ACCOUNT:apps/$APP/branches/$BRANCH"
  local oidc_arn="arn:aws:iam::$ACCOUNT:oidc-provider/$GITHUB_OIDC"

  # GitHub: only this repo's main branch, only this Lambda and this site.
  aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$oidc_arn" >/dev/null 2>&1 ||
    aws iam create-open-id-connect-provider --url "https://$GITHUB_OIDC" --client-id-list sts.amazonaws.com >/dev/null
  put_role portfolio-github-deploy "$(cat <<JSON
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Federated":"$oidc_arn"},
"Action":"sts:AssumeRoleWithWebIdentity","Condition":{"StringEquals":{
"$GITHUB_OIDC:aud":"sts.amazonaws.com","$GITHUB_OIDC:sub":"repo:$REPO:ref:refs/heads/$BRANCH"}}}]}
JSON
  )" "$(cat <<JSON
{"Version":"2012-10-17","Statement":[
{"Effect":"Allow","Action":["lambda:GetFunction","lambda:GetFunctionConfiguration","lambda:UpdateFunctionCode","lambda:InvokeFunction"],"Resource":"$function_arn"},
{"Effect":"Allow","Action":["amplify:StartJob","amplify:GetJob"],"Resource":["$branch_arn","$branch_arn/jobs/*"]}]}
JSON
  )"

  # Site: may only call the tracking API.
  local api_arn="arn:aws:execute-api:$AWS_REGION:$ACCOUNT:$API/$STAGE"
  put_role portfolio-site "$(service_trust amplify.amazonaws.com)" \
    "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"execute-api:Invoke\",\"Resource\":[\"$api_arn/GET/$FUNCTION\",\"$api_arn/POST/$FUNCTION\"]}]}"

  # Lambda: may only add to and read this table, and write its own logs.
  put_role portfolio-handler-role "$(service_trust lambda.amazonaws.com)" "$(cat <<JSON
{"Version":"2012-10-17","Statement":[
{"Effect":"Allow","Action":["dynamodb:PutItem","dynamodb:Scan"],"Resource":"arn:aws:dynamodb:$AWS_REGION:$ACCOUNT:table/$TABLE"},
{"Effect":"Allow","Action":["logs:CreateLogStream","logs:PutLogEvents"],"Resource":"arn:aws:logs:$AWS_REGION:$ACCOUNT:log-group:/aws/lambda/$FUNCTION:*"}]}
JSON
  )"
  echo "Waiting for the new roles to take effect"
  sleep 15

  aws lambda update-function-configuration --function-name "$FUNCTION" --memory-size 512 --timeout 10 \
    --role "arn:aws:iam::$ACCOUNT:role/portfolio-handler-role" >/dev/null
  aws lambda wait function-updated-v2 --function-name "$FUNCTION"
  aws logs put-retention-policy --log-group-name "/aws/lambda/$FUNCTION" --retention-in-days 30
  curl --fail --silent --show-error --max-time 20 --output /dev/null "$API_URL"
  echo "Lambda updated and answering"

  aws dynamodb update-table --table-name "$TABLE" --deletion-protection-enabled >/dev/null
  aws dynamodb wait table-exists --table-name "$TABLE"
  aws dynamodb update-continuous-backups --table-name "$TABLE" \
    --point-in-time-recovery-specification PointInTimeRecoveryEnabled=true >/dev/null
  aws apigatewayv2 update-stage --api-id "$API" --stage-name "$STAGE" \
    --default-route-settings ThrottlingRateLimit=10,ThrottlingBurstLimit=20 >/dev/null

  # GitHub Actions now starts builds of main, so Amplify must not.
  local variables
  variables="$(aws amplify get-branch --app-id "$APP" --branch-name "$BRANCH" --query branch.environmentVariables --output json |
    python3 -c 'import json,sys; v=json.load(sys.stdin) or {}; v["ANALYTICS_SIGNED"]="true"; print(json.dumps(v))')"
  aws amplify update-branch --app-id "$APP" --branch-name "$BRANCH" --no-enable-auto-build \
    --compute-role-arn "arn:aws:iam::$ACCOUNT:role/portfolio-site" --environment-variables "$variables" >/dev/null

  gh variable set AWS_DEPLOY_ROLE_ARN --repo "$REPO" --body "arn:aws:iam::$ACCOUNT:role/portfolio-github-deploy"
  gh variable set AMPLIFY_APP_ID --repo "$REPO" --body "$APP"
  echo "Done. The site deploys from GitHub from now on, starting with the next merge to $BRANCH."
}

protect_branch() {
  gh api --method PUT "repos/$REPO/branches/$BRANCH/protection" --silent --input - <<'JSON'
{"required_status_checks":{"strict":false,"contexts":["Check site","Check Lambda"]},
 "enforce_admins":true,
 "required_pull_request_reviews":{"required_approving_review_count":0},
 "restrictions":null}
JSON
  echo "$BRANCH now needs a pull request with passing checks"
}

status_of() { curl --silent --output /dev/null --max-time 20 --write-out '%{http_code}' "$1" || true; }

require_signing() {
  load_context
  local site direct
  site="$(status_of "$SITE/api/analytics?check=$(date +%s)")"
  [ "$site" = 200 ] || { echo "The site's stats are not working yet (got $site). Nothing changed."; exit 1; }
  backup require-signing

  aws apigatewayv2 update-route --api-id "$API" --route-id "$ROUTE" --authorization-type AWS_IAM >/dev/null
  echo "Waiting for the change and for the 60-second stats cache to expire"
  sleep 75
  site="$(status_of "$SITE/api/analytics?check=$(date +%s)")"
  direct="$(status_of "$API_URL")"
  if [ "$site" != 200 ] || [ "$direct" != 403 ]; then
    aws apigatewayv2 update-route --api-id "$API" --route-id "$ROUTE" --authorization-type NONE >/dev/null
    echo "Undone: the site got $site (want 200) and a direct call got $direct (want 403)."
    exit 1
  fi
  aws apigatewayv2 delete-cors-configuration --api-id "$API"
  echo "Done. The site works and direct calls are refused."
}

case "${1:-}" in
  prepare) prepare ;;
  protect-branch) protect_branch ;;
  require-signing) require_signing ;;
  *) sed -n '2,9p' "$0"; exit 1 ;;
esac
