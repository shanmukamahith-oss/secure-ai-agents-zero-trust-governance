#!/usr/bin/env bash
set -euo pipefail
: "${PROJECT_ID:?}" "${PROJECT_NUMBER:?}" "${ORGANIZATION_ID:?}" "${REGION:?}" "${INSTANCE_ID:?}" "${TOOL_NAME:?}"
[[ $INSTANCE_ID =~ ^[0-9]+$ && $(gcloud config get-value project 2>/dev/null) == "$PROJECT_ID" ]] || exit 1
prefix="projects/$PROJECT_ID/locations/$REGION"
identity="principal://agents.global.org-$ORGANIZATION_ID.system.id.goog/resources/aiplatform/projects/$PROJECT_NUMBER/locations/$REGION/reasoningEngines/$INSTANCE_ID"
headers=(-H "Authorization: Bearer $(gcloud auth application-default print-access-token)" -H "X-Goog-User-Project: $PROJECT_ID")
deployed=$(curl -fsS "${headers[@]}" \
  "https://$REGION-aiplatform.googleapis.com/v1beta1/$prefix/reasoningEngines/$INSTANCE_ID?fields=spec.effectiveIdentity,spec.deploymentSpec")
principal=$(jq -er .spec.effectiveIdentity <<<"$deployed")
[[ "principal://${principal#principal://}" == "$identity" ]] || exit 2
jq -e '.spec.deploymentSpec.agentGatewayConfig.agentToAnywhereConfig.agentGateway | endswith("/gateway-egress")' <<<"$deployed" >/dev/null
service=$(curl -fsS "${headers[@]}" "https://agentregistry.googleapis.com/v1alpha/$prefix/services/$TOOL_NAME")
uuid=$(jq -er '.registryResource|select(contains("/mcpServers/"))|split("/")[-1]' <<<"$service")
[[ $uuid =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
sa="$PROJECT_NUMBER-compute@developer.gserviceaccount.com"
agentset="principalSet://agents.global.org-$ORGANIZATION_ID.system.id.goog/attribute.platformContainer/aiplatform/projects/$PROJECT_NUMBER"
gcloud projects add-iam-policy-binding "$PROJECT_ID" --member="$agentset" --role=roles/browser --condition=None --format=none
for member in "serviceAccount:$sa" "$identity"; do
  gcloud run services add-iam-policy-binding "$TOOL_NAME" --region="$REGION" --project="$PROJECT_ID" \
    --role=roles/run.invoker --member="$member" --format=none
done
# Limit this fallback grant to the disposable training service account.
gcloud iam service-accounts add-iam-policy-binding "$sa" --member="$identity" \
  --project="$PROJECT_ID" --role=roles/iam.serviceAccountTokenCreator --format=none
endpoint="https://iap.googleapis.com/v1/projects/$PROJECT_NUMBER/locations/$REGION/iap_web/agentRegistry/mcpServers/$uuid"
# Preserve any existing bindings and the policy etag.
curl -fsS "${headers[@]}" -X POST -H 'Content-Type: application/json' -d '{}' "$endpoint:getIamPolicy" |
  jq --arg identity "$identity" '
    .bindings //= [] |
    if any(.bindings[]; .role=="roles/iap.egressor" and (.condition|not)) then
      (.bindings[]|select(.role=="roles/iap.egressor" and (.condition|not)).members) |= (. + [$identity] | unique)
    else .bindings += [{role:"roles/iap.egressor", members:[$identity]}] end | {policy:.}' |
  curl -fsS "${headers[@]}" -X POST -H 'Content-Type: application/json' --data-binary @- "$endpoint:setIamPolicy" |
  jq -e --arg id "$identity" 'any(.bindings[]; .role=="roles/iap.egressor" and (.members|index($id)!=null))'
bash "$(dirname "$0")/apply.sh" enforce
