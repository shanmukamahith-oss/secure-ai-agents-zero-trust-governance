#!/usr/bin/env bash
# Source in a dedicated development shell with PROJECT_ID and REGION exported.
: "${PROJECT_ID:?Select a project}" "${REGION:?Select a region}"
if [[ $(gcloud config get-value project 2>/dev/null) != "$PROJECT_ID" ]]; then
  echo "Active project mismatch" >&2
  return 1
fi
export PROJECT_NUMBER=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
export ORGANIZATION_ID=$(gcloud projects get-ancestors "$PROJECT_ID" --format=json |
  jq -r '.[] | select(.type=="organization") | .id')
export USER_PROJECT_OVERRIDE=true GOOGLE_BILLING_PROJECT="$PROJECT_ID"
export AGENT_NAME=hello-world-agent TOOL_NAME=agents-everywhere-sample-tool
export PATH="$HOME/.local/bin:$PATH"
if [[ ! $PROJECT_NUMBER =~ ^[0-9]+$ ]]; then return 1; fi
gcloud auth application-default print-access-token >/dev/null || return 1
gcloud beta services identity create --service=aiplatform.googleapis.com --project="$PROJECT_ID" --quiet || return 1
for binary in terraform jq agents-cli curl; do
  command -v "$binary" >/dev/null || { echo "Install $binary first" >&2; return 1; }
done
printf 'Environment checked. Use an isolated directory for the project assets.\n'
