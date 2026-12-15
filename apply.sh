#!/usr/bin/env bash
# Drive the supplied network, registry, gateway and model_armor modules.
set -euo pipefail
: "${PROJECT_ID:?}" "${PROJECT_NUMBER:?}" "${REGION:?}" "${INFRA_DIR:?Path to the Terraform root}"
[[ $(gcloud config get-value project 2>/dev/null) == "$PROJECT_ID" ]] || exit 1
[[ $(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)') == "$PROJECT_NUMBER" ]] || exit 1
[[ -f "$INFRA_DIR/main.tf" && -f "$INFRA_DIR/gateway/main.tf" ]] || exit 1
iap=false
armor=false
targets=()
case "${1:-}" in
  base) ;;
  enforce) iap=true; targets=(-target=module.gateway) ;;
  protect)
    iap=true
    armor=true
    targets=(-target=module.model_armor
      -target=module.gateway.google_network_services_authz_extension.model_armor
      -target=module.gateway.google_network_security_authz_policy.model_armor)
    ;;
  *) echo 'Choose base, enforce or protect' >&2; exit 1 ;;
esac
tf=(terraform -chdir="$INFRA_DIR")
"${tf[@]}" init -input=false
"${tf[@]}" validate
vars=(
  -var="project_id=$PROJECT_ID" -var="project_number=$PROJECT_NUMBER"
  -var="organization_id=${ORGANIZATION_ID:-}" -var="region=$REGION"
  -var="enable_iap_enforcement=$iap" -var="enable_model_armor=$armor"
  -var=agent_gateway_name=gateway-egress -var=artifact_registry_repo=agent-repo
  -var=vpc_network_name=governed-agent-vpc -var=subnet_name=agent-private-subnet
  -var=network_attachment_name=gateway-egress-na
  -var=model_armor_request_template_id=agw-request-template
  -var=model_armor_response_template_id=agw-response-template
  -var=model_armor_inspect_template_id=agw-ssn-inspect-template
  -var=model_armor_deidentify_template_id=agw-ssn-redaction-template
  -var=enable_vertex_ai_integration=true -var=vertex_ai_inspect_only=false
)
"${tf[@]}" apply -lock-timeout=600s "${vars[@]}" "${targets[@]}"
mode=$(gcloud compute network-attachments describe gateway-egress-na \
  --project="$PROJECT_ID" --region="$REGION" --format='value(connectionPreference)')
[[ $mode == ACCEPT_AUTOMATIC ]] || exit 2
printf 'PSC attachment mode verified for phase %s\n' "$1"
