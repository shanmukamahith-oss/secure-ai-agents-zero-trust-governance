# Secure AI agents with a regional gateway

A principal can have permission to call a tool while the message itself still contains sensitive information. This project separates the identity decision from the content decision and verifies both along the same Gemini Enterprise Agent Platform request path.

```mermaid
flowchart LR
  C[Authenticated client] --> R[Agent Runtime]
  R -->|Discover tool| S[Agent Registry]
  R --> G[Regional Agent Gateway]
  G --> I[IAP request authorization]
  I --> M[Model Armor content authorization]
  M --> D[Sensitive Data Protection]
  D --> T[Cloud Run MCP tool]
  T --> L[Cloud Logging]
```

## Implementation

| Change | Why it matters |
| --- | --- |
| 1 · Bootstrap | Validate the active project and Application Default Credentials before touching infrastructure. |
| 2 · Network | Terraform creates the VPC, subnet, PSC network attachment and regional gateway. Start in dry-run mode. |
| 3 · Runtimes | Register three JSON-RPC tool schemas and an HTTP JSON agent. Resolve the deployed instance ID and attach the gateway while retaining the package. |
| 4 · Access | Compare the effective principal to the intended runtime. Bind invocation and egress rights to that identity and enable the request policy. |
| 5 · Invocation | Check a geography answer and look for a successful POST in the service logs during the same test window. |
| 6 · Content | Connect request and response templates to a separate content policy. Replace matched identifiers with their information type. |
| 7 · Validation | Distinguish a content intervention from an IAM error. Require a replacement label and reject responses with residual raw identifiers. |
| 8 · Release | Inventory the exact engine, two policies and gateway before running the isolated environment's cleanup helper. |

## Observations

The base deployment added 19 resources. The network attachment reported `ACCEPT_AUTOMATIC`. The registry returned all three expected tool names and the deployed agent reported `gateway-egress`. With IAP enforced, the runtime returned Paris and Cloud Logging recorded an HTTP 200 POST. The Model Armor request template exposed enabled prompt filtering at medium confidence and above, with advanced data protection.

A synthetic instruction asking for a color triggered an HTTP 403 content intervention. A fictional employee record returned the replacement label `[US_SOCIAL_SECURITY_NUMBER]` with the original identifier absent. All six cloud checkpoints passed for **100/100** before cleanup. Three local tests covered the service contracts, destination validation and both privacy outcomes.

## Reproduce

Run the local checks on Python 3.12 without cloud credentials.

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install pytest requests
python -m pytest -q
```

For a live run, use a disposable organization project with billing, regional Agent Gateway availability, a supported Agent Runtime, and the required API and IAM administration permissions. Install Google Cloud CLI, Terraform, jq, Bash, curl and Git. Live resources incur charges.

The live path uses the provided networking, registry, gateway and Model Armor modules, the training runtime adapters, and the cleanup helper. Supply an authorized copy of that asset bundle under `ASSET_ROOT`. The public Python examples describe the ADK and MCP contracts. The three Terraform files form a separate reference root for the gateway and policies. They assume an existing subnet, enabled APIs and service identities. Keep them separate from the training modules to avoid managing a resource twice.

```bash
export PROJECT_ID=YOUR_PROJECT_ID REGION=YOUR_REGION
export ASSET_ROOT="$PWD/lab" INFRA_DIR="$PWD/lab/terraform"
gcloud config set project "$PROJECT_ID"
gcloud auth application-default login
python -m pip install google-agents-cli==0.6.1
mkdir -p "$ASSET_ROOT"
gcloud storage cp -r "gs://$PROJECT_ID-bucket/*" "$ASSET_ROOT/"
source ./bootstrap.sh
bash apply.sh base
bash deploy.sh
# Wait for the runtime and registry operations to finish.
export INSTANCE_ID=YOUR_RETURNED_ENGINE_ID
bash authorize.sh
bash query.sh
bash protect.sh
```

Use approved synthetic inputs to verify the filter and de-identification paths. Save only the test responses outside the checkout. Run `python validate.py /path/to/intervention /path/to/redaction`. An operation ID confirms acceptance of a deployment request. Read back the deployment configuration before testing traffic.

Run `bash cleanup.sh` for an inventory check, followed by `bash cleanup.sh --release` once the results are recorded. Release any remaining billable resources through the owner of the disposable project.

## Scope and tradeoffs

The sample Cloud Run endpoint allows unauthenticated traffic as part of the exercise. The observations establish enforcement on the gateway path only. A production system also needs restricted origin ingress, a dedicated service account and audited credential delegation. The portable patch preserves existing runtime environment settings. The managed training runtime used two environment-specific compatibility flags. No provider credentials, raw records, infrastructure state or assigned project identifiers are included.
