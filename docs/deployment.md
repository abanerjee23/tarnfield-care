# Deployment and operations

## Cloud audit on 14 December 2026

Scope was the configured project `gemini-enterprise-learning`. Project billing was
enabled at inspection. The project-filtered December 1–14 Billing Report showed
one nonzero SKU, **Vector Search V2 Data Stored**. Monitoring returned no Cloud
Run requests or container-instance samples and no Agent Runtime requests or
CPU/memory allocation samples in the preceding seven days. No local process
was listening on the documented chat, gateway, dashboard proxy or playground ports.

**Decision on 14 December 2026.** Keep project billing linked and preserve all
stored data, including the policy corpus and its backing collection. The
collection continues to incur vector storage charges between chat requests.

| Area | Inventory at inspection |
|---|---|
| Retrieval | One serverless RAG corpus in `us-central1`, containing the returns policy, catalogue and legacy billing policy. One matching Vector Search 2.0 collection (`vertex-rag-7537785527102078976`), with no collection indexes. Storage accrued charges while the collection existed. |
| Agent and reviewer | One legacy Agent Runtime with minimum 0 and maximum 10 instances, 16 sessions and six memories. One Cloud Run reviewer service with no configured minimum and request-based CPU. No Cloud Run jobs. |
| Other storage | One Firestore database with PITR disabled and no backup schedule. One Artifact Registry repository (930,008,425 bytes), one Cloud Build bucket (seven object versions, 3,632,419 bytes) and two enabled secret versions. Two hidden BigQuery datasets were visible. One listed no tables and table-list access was denied for the other. |
| Compute and triggers | No Compute Engine VMs, disks, snapshots, instance group managers, reservations, commitments, forwarding rules or routers. The reserved address was internal VPC peering. No Cloud SQL instances or Pub/Sub topics/subscriptions. Global and `us-central1` Cloud Build checks found no active builds or repository triggers. |
| AI hosting | Regional Vertex checks found no model endpoints, deployed index endpoints, persistent resources, custom jobs, batch prediction jobs, pipelines or notebook runtimes. A Firebase Hosting site had no releases. |

The audit used service-specific APIs. Cloud Asset Inventory was disabled.
The local Gemini key belongs to this project. Its project-scoped API request metric returned no samples over seven days.
The [cost guide](costs.md#checking-idle-cost) explains how to repeat the billing check.
Billing reports can lag usage. [Google Cloud reporting delays](https://docs.cloud.google.com/billing/docs/how-to/resolve-issues#delayed_billing).

## October deployment and recovery reference

The following addresses and rollout observations were recorded on 1 October 2026.
The local customer gateway executes the current policy agent. The private reviewer
and the deployed multi-agent workflow belong to the earlier build. Braintrust
integration and public customer hosting remain pending.

| Component | Location or address | Verified state and boundary |
|---|---|---|
| Customer chat — product frontend | [Open Tarnfield Care](http://127.0.0.1:3010) | Local Next.js application; not publicly hosted |
| Google project | `gemini-enterprise-learning` / `823305428259` | Existing project for this application's cloud resources |
| Agent Runtime | `projects/823305428259/locations/us-central1/reasoningEngines/3469440221970432000` | Existing runtime updated in place for Arize; a normal frontend chat was verified after rollout |
| Support Operations | [Cloud Run dashboard](https://support-ops-dashboard-tdghggm6ma-uc.a.run.app/ops/) | Private reviewer application, not the customer frontend |
| Cloud Run service | `support-ops-dashboard`, region `us-central1` | Latest ready revision `support-ops-dashboard-00004-nt7`; Ready, ConfigurationsReady and RoutesReady all true |
| Chat gateway | `http://127.0.0.1:8081` | Local server-side runner for current source with managed state |
| ADK playground | `http://127.0.0.1:8080` | Alternative local interface, started by `make playground` |
| Legacy Arize AX | Project `tarnfield-customer-bot` in the configured Arize space | Earlier deployed trace delivery and calibration are recorded |

Agent Runtime is configured with **min instances 0, max instances 10**. A ready
service may scale to zero and incur a cold start. This inventory is a dated
check, not continuous uptime monitoring. Firestore stores deployed support
actions; managed sessions and Memory Bank hold conversation state. The RAG
corpus is resolved by display name rather than a hardcoded corpus ID.

## Open the private Cloud Run dashboard

The canonical service URL reported by Google Cloud is
`https://support-ops-dashboard-tdghggm6ma-uc.a.run.app`; the UI is at `/ops/`.
Anonymous GET `/ops/` returned **403** during verification, as expected for a
private service. Direct browser navigation does not send Cloud Run's required
authentication token, even when the browser is signed into a permitted Google
account. The proxy below supplies the active CLI account's token for browser
requests. This is distinct from a missing IAM permission. A Cloud Run readiness
check does not establish that every authenticated business workflow has just
been retested.

Authenticate the Google Cloud CLI with an account permitted to invoke the
service, then start its authenticated local proxy:

```bash
gcloud auth login
gcloud run services proxy support-ops-dashboard \
  --project=gemini-enterprise-learning --region=us-central1 --port=8090
```

Open `http://127.0.0.1:8090/ops/`. Application reviewer admission must also be
configured. The deployed MVP uses `cloud_run_iam` mode and maps admitted IAM
invokers to **one configured reviewer**. It does not attribute each admitted
person independently. IAP-based identity and a viewer/reviewer/admin permission
design are future launch requirements. Do not make the service public to work
around a 403.

For programmatic calls, Cloud Run requires a permitted identity and an ID token
with the correct service audience. The authenticated proxy is the simplest
manual review path. See [Google's service authentication guide](https://docs.cloud.google.com/run/docs/authenticating/service-to-service).
Google also documents [authenticated browser access through the local proxy](https://docs.cloud.google.com/run/docs/authenticating/developers).

## Run the customer frontend against the current agent

Follow [the frontend setup guide](frontend.md). Model calls use the
Gemini Developer API; cloud retrieval and managed services use Google Application
Default Credentials (ADC). CLI login and ADC login are separate credential
paths.

```bash
gcloud auth application-default login
npm --prefix frontend ci
make chat-gateway
```

Run `make chat-ui` in another terminal and open `http://127.0.0.1:3010`. The
gateway reads ignored `deployment_metadata.json` or the environment variable
`DEPLOYED_AGENT_RUNTIME_ID`. A fresh clone can use the metadata example after
filling the actual resource, or set this variable before starting the gateway:

```bash
export DEPLOYED_AGENT_RUNTIME_ID=projects/823305428259/locations/us-central1/reasoningEngines/3469440221970432000
```

Keep the gateway's cloud credentials and API keys on the server. A signed
anonymous demonstration identity does not provide verified customer login or
order ownership. Those checks belong in a production identity design before
hosting this frontend publicly.

## Configuration and secrets

| Setting | Local location | Deployed location |
|---|---|---|
| Non-secret project, RAG and legacy Arize settings | `.env`, copied from `.env.example` | Runtime environment configuration |
| `GEMINI_API_KEY` | Ignored `.env.local`, copied from `.env.local.example` | Secret Manager `gemini-api-key:latest` |
| `ARIZE_API_KEY` (legacy exporter) | Ignored `.env.local` | Secret Manager `arize-api-key:latest` |
| Runtime resource | Ignored deployment metadata or gateway environment | Existing managed runtime resource |

`agents-cli deploy` reads `.env` into deployed environment variables and does
not load `.env.local`. Keep `.env` secret-free. The runtime's service identity
needs access to the referenced secret versions; do not place key values in
command arguments, logs or browser configuration. The Arize rollout retained
both secret bindings and the existing runtime ID.

## Update the existing runtime

First make the change reviewable: run appropriate regression checks, inspect
configuration differences and identify the last known working source/config.
For behavioural changes, use the [evaluation guide](evaluation.md) under a
controlled synthetic-data budget. Preserve the resource ID and managed state.

After deployment approval, the following in-place update path applies to the
existing runtime with its legacy Arize configuration:

```bash
env -u GOOGLE_APPLICATION_CREDENTIALS agents-cli deploy \
  --project=gemini-enterprise-learning --region=us-central1 --update-only \
  --secrets=GEMINI_API_KEY=gemini-api-key:latest,ARIZE_API_KEY=arize-api-key:latest \
  --no-wait
env -u GOOGLE_APPLICATION_CREDENTIALS agents-cli deploy --status
```

The environment override avoids a stale custom credential-file path; it still
requires working ADC. This command updates the agent, not the separate dashboard
or a public customer UI. Review generated deployment metadata and startup logs
after completion. Verify one synthetic frontend turn and confirm delivery to
the trace destination configured on that runtime.

Do not recreate the runtime to solve a telemetry issue: that changes its identity
and disrupts the managed-session path. The SDK/CLI deployment and manually
provisioned services already own resources that must be reconciled/imported
before Terraform adoption. A broad `terraform apply` is not a prerequisite for
this in-place update.

## Release checks and recovery

| Check or symptom | Operational response |
|---|---|
| Python/frontend regression | Run the relevant checks listed in [frontend guide](frontend.md#verification-and-release); use an unused integration-server port |
| Quality change | Use the [evaluation guide](evaluation.md) to review critical cases and held-out results |
| Agent latency or timeout | Inspect root-trace duration and slow model/tool spans; the gateway defaults to a 120s turn limit and 30s API-operation limit, and the frontend proxy has a 150s timeout |
| Stream stopped or interrupted | Reload conversation history before resending; visible Stop does not guarantee server cancellation |
| Missing trace | For the existing exporter, use the [legacy Arize checks](arize-observability.md#troubleshooting-and-monitoring-gaps). For Braintrust rollout, use the [integration verification plan](observability.md#verify-the-integration) |
| Dashboard 403 | Check the Google account, service invocation permission and application reviewer configuration; keep private access intact |
| Wrong or missing runtime resource | Check gateway environment and ignored deployment metadata against the inventory above |
| Retrieval failure | Inspect ADC, project, region and `make rag-status`; ingestion and project-wide RAG mode changes need deliberate review |

Current source has no action-writing path. Legacy deployed-action scripts were
removed and must not be used as current health checks. Live model/memory smokes
still use cloud services and may write synthetic session/memory data. Current
checks do not justify resetting sessions, deleting the runtime or removing a
corpus as a routine repair.

For agent rollback, retain the previous tested source, lockfile, non-secret
configuration and secret references, then perform an approved in-place update
from that version and repeat verification. There is no automated agent rollback
pipeline configured here. A Cloud Run rollback can route traffic to a known
working existing revision after its compatibility is checked; that is separate
from an Agent Runtime update. Disabling the existing Arize exporter with
`ARIZE_ENABLED=false` requires a runtime configuration update.

## Customer launch gaps

Public frontend hosting, verified customer identity/order ownership, abuse/rate/quota controls, Braintrust integration, held-out judge validation, fresh-output quality gates,
measured latency, policy freshness ownership, retention/consent, alerts,
CI/CD and a rehearsed rollback remain open. Readiness of the two deployed
services does not resolve these product requirements.

See [the build plan](build-plan.md), [cost guide](costs.md) and
[engineering notes](engineering-notes.md) for evidence and tradeoffs.
