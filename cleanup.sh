#!/usr/bin/env bash
# Inventory first. Only delegate to the supplied cleanup helper in an isolated workspace.
set -euo pipefail
: "${PROJECT_ID:?}" "${REGION:?}" "${ASSET_ROOT:?}" "${INSTANCE_ID:?}"
[[ $(gcloud config get-value project 2>/dev/null) == "$PROJECT_ID" ]] || exit 1
[[ "$INSTANCE_ID" =~ ^[0-9]+$ ]] || exit 1
api="https://$REGION-aiplatform.googleapis.com/v1/projects/$PROJECT_ID/locations/$REGION/reasoningEngines"
inventory() {
  engines=$(curl -fsS "$api" -H "Authorization: Bearer $(gcloud auth print-access-token)" |
    jq -er 'if .nextPageToken then error("Additional runtimes present") else
      [.reasoningEngines[]? | .name | split("/")[-1]] | join(",") end')
  args=(--location="$REGION" --project="$PROJECT_ID" --format='value(name.basename())')
  policies=$(gcloud network-security authz-policies list "${args[@]}" | sort | paste -sd,)
  gateways=$(gcloud network-services agent-gateways list "${args[@]}" | sort | paste -sd,)
}
inventory
[[ $engines == "$INSTANCE_ID" && $policies == gateway-egress-iap-policy,gateway-egress-ma-policy && $gateways == gateway-egress ]] || {
  echo "Inventory differs from the dedicated demonstration. Stop and review." >&2
  exit 2
}
if [[ ${1:-} != --release ]]; then
  echo 'One matching runtime, two policies and one gateway. Use --release after verification.'
  exit 0
fi
bash "$ASSET_ROOT/scripts/lab-cleanup.sh"
for attempt in {1..30}; do
  inventory
  if [[ -z "$engines$policies$gateways" ]]; then echo 'Release verified'; exit 0; fi
  sleep 10
done
echo 'Resources still visible in the selected region' >&2
exit 3
