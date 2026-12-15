#!/usr/bin/env bash
set -euo pipefail
bash "$(dirname "$0")/apply.sh" protect
for direction in request response; do
  resource="projects/$PROJECT_ID/locations/$REGION/templates/agw-$direction-template"
  curl -fsS "https://modelarmor.$REGION.rep.googleapis.com/v1alpha/$resource" \
    -H "Authorization: Bearer $(gcloud auth application-default print-access-token)" |
    jq -er --arg suffix "/agw-$direction-template" '.name | select(endswith($suffix)) | split("/")[-1]'
done
