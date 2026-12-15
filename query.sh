#!/usr/bin/env bash
set -euo pipefail
: "${PROJECT_ID:?}" "${REGION:?}" "${INSTANCE_ID:?}" "${TOOL_NAME:?}"
[[ $(gcloud config get-value project 2>/dev/null) == "$PROJECT_ID" && $INSTANCE_ID =~ ^[0-9]+$ ]] || exit 1
endpoint="https://$REGION-aiplatform.googleapis.com/v1beta1/projects/$PROJECT_ID/locations/$REGION/reasoningEngines/$INSTANCE_ID"
start=$(date -u +%FT%TZ)
reply=$(jq -n --arg message 'What is the capital of France?' \
  '{classMethod:"stream_query",input:{message:$message}}' |
  curl --max-time 95 -fsS -X POST "$endpoint:streamQuery" -H "X-Goog-User-Project: $PROJECT_ID" \
    -H "Authorization: Bearer $(gcloud auth application-default print-access-token)" \
    -H 'Content-Type: application/json' --data-binary @-)
grep -Fq Paris <<<"$reply" || { echo 'Expected a Paris result' >&2; exit 2; }
filter="resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"$TOOL_NAME\" AND httpRequest.status=200 AND httpRequest.requestMethod=\"POST\" AND timestamp>=\"$start\""
for attempt in {1..12}; do
  status=$(gcloud logging read "$filter" --project="$PROJECT_ID" --limit=1 --format='value(httpRequest.status)')
  if [[ $status == 200 ]]; then
    echo 'Paris returned and HTTP 200 POST observed in the test window'
    exit 0
  fi
  sleep 5
done
echo 'Response received but no matching service log yet' >&2
exit 3
