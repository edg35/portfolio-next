#!/usr/bin/env bash
# Starts an Amplify build of this commit and waits for it to finish.
set -euo pipefail

: "${AMPLIFY_APP_ID:?Set the AMPLIFY_APP_ID repository variable}"
: "${GITHUB_SHA:?GITHUB_SHA is not set}"
BRANCH=main
POLL_SECONDS="${POLL_SECONDS:-15}"

job="$(aws amplify start-job --app-id "$AMPLIFY_APP_ID" --branch-name "$BRANCH" \
  --job-type RELEASE --commit-id "$GITHUB_SHA" --query jobSummary.jobId --output text)"
echo "Amplify build $job started"

for _ in $(seq 1 100); do
  status="$(aws amplify get-job --app-id "$AMPLIFY_APP_ID" --branch-name "$BRANCH" \
    --job-id "$job" --query job.summary.status --output text)"
  case "$status" in
    SUCCEED) echo "Site deployed"; exit 0 ;;
    FAILED | CANCELLED) echo "::error::Amplify build $job ended as $status"; exit 1 ;;
  esac
  sleep "$POLL_SECONDS"
done
echo "::error::Amplify build $job did not finish in time"
exit 1
