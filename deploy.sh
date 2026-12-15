#!/usr/bin/env bash
# The supplied runtime adapters remain in a separate, licensed workspace.
set -euo pipefail
: "${PROJECT_ID:?}" "${PROJECT_NUMBER:?}" "${REGION:?}" "${ASSET_ROOT:?}" "${TOOL_NAME:?}" "${AGENT_NAME:?}"
[[ $(gcloud config get-value project 2>/dev/null) == "$PROJECT_ID" ]] || exit 1
here=$(cd "$(dirname "$0")" && pwd)
common=(--project="$PROJECT_ID" --region="$REGION")
cd "$ASSET_ROOT/mcp-servers/sample-tool"
# This is the disposable sample service. Use a private authenticated backend for real data.
gcloud run deploy "$TOOL_NAME" "${common[@]}" --source=. --memory=4Gi --cpu=1 \
  --min-instances=1 --max-instances=10 --concurrency=8 --no-cpu-throttling \
  --allow-unauthenticated --port=8080 --update-env-vars=AGENT_VERSION=0.1.0 \
  --service-account="$PROJECT_NUMBER-compute@developer.gserviceaccount.com"
url=$(gcloud run services describe "$TOOL_NAME" "${common[@]}" --format='value(status.url)')
python "$here/registry.py" "$TOOL_NAME" "$url"
cd "$ASSET_ROOT/agents/hello_agent"
git init -q
git add -- app Dockerfile agents-cli-manifest.yaml pyproject.toml requirements.txt uv.lock __init__.py
agents-cli deploy "${common[@]}" --agent-identity --no-confirm-project
base="https://$REGION-aiplatform.googleapis.com/v1beta1/projects/$PROJECT_ID/locations/$REGION/reasoningEngines"
headers=(-H "Authorization: Bearer $(gcloud auth print-access-token)" -H "X-Goog-User-Project: $PROJECT_ID")
engine=$(curl -fsS "${headers[@]}" "$base" | jq -er --arg name "$AGENT_NAME" \
  '[.reasoningEngines[]|select(.displayName==$name or .displayName==($name|gsub("-";"_")))] |
   if length==1 then .[0].name|split("/")[-1] else error("Expected one matching engine") end')
[[ $engine =~ ^[0-9]+$ ]] || exit 2
gateway="projects/$PROJECT_ID/locations/$REGION/agentGateways/gateway-egress"
# Retain the deployed package and existing environment when attaching the gateway.
spec=$(curl -fsS "${headers[@]}" "$base/$engine" | jq -c --arg gateway "$gateway" \
  '{spec:({deploymentSpec:{agentGatewayConfig:{agentToAnywhereConfig:{agentGateway:$gateway}}}} +
   (if .spec.packageSpec then {packageSpec:.spec.packageSpec} else {} end))}')
mask=spec.deploymentSpec.agentGatewayConfig
if jq -e '.spec.packageSpec' >/dev/null <<<"$spec"; then mask+=,spec.packageSpec; fi
curl -fsS -X PATCH "${headers[@]}" -H 'Content-Type: application/json' \
  "$base/$engine?updateMask=$mask" --data-binary @- <<<"$spec" | jq -er '.name'
python "$here/registry.py" "$AGENT_NAME" "$base/$engine"
printf 'Wait for both operations, then export INSTANCE_ID=%s\n' "$engine"
