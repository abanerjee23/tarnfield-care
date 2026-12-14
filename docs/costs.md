# Cost and measurement

The aim is useful, supported guidance at a predictable cost per successful
answer. The single-agent design has no representative cost baseline yet.

## Current cost drivers

| Component | What to measure |
|---|---|
| Gemini 3.8 Flash | Input/output tokens, thinking where billed, retries and longer histories |
| Google Cloud RAG | Ingestion, embeddings, storage and retrieval; inspect region and billing mode |
| Managed sessions and Memory Bank | Stored history, retention, recall and memory generation |
| Agent hosting | Runtime compute, cold starts and scaling after release |
| Braintrust (planned) | Trace volume, retention, account plan and scorer usage |
| Evaluation | Judge model, cases, repetitions, failures and re-grading |
| Supporting services | Secrets, build artifacts and native Cloud logging/trace |
| Public frontend | Hosting choice and traffic; not yet deployed |

Model calls use the Gemini Developer API; retrieval and managed state use Google
Cloud. Keep these billing paths separate. One intended model response is not a
fixed price per turn: retries, context length and memory work still matter.

## Checking idle cost

On 14 December 2026 the project-filtered Billing Report showed **0.42 GiB-month
of Vector Search V2 Data Stored** for December 1–14. It was the only SKU with
a nonzero displayed subtotal. The named corpus and its Vector Search collection
shared the same numeric ID. Serverless RAG can retain billable vectors between
requests. [Google's serverless RAG pricing notes](https://docs.cloud.google.com/gemini/platform/build/rag-engine/serverless-mode#pricing).

1. Check the billing link with `gcloud billing projects describe gemini-enterprise-learning`.
2. In Billing → Reports, select only this project, choose the usage dates and group by SKU. Check credits, currency and the last reported usage date.
3. Use `make rag-status` for the configured region. Check Vector Search 2.0 collections separately, including after any corpus removal. Match the collection name to the corpus ID.
4. Check the retained services and recent monitoring signals in the [deployment inventory](deployment.md#cloud-audit-on-14-december-2026). Reconcile usage dates after reporting catches up.

Removing a named corpus interrupts live policy retrieval. Unprovisioning Spanner
affects RAG data across the project and region. Unlinking billing affects the
whole project and can permanently remove resources. Prior usage can still post
after shutdown. [Google Cloud billing controls](https://docs.cloud.google.com/billing/docs/how-to/modify-project#disable_billing_for_a_project).

## What has been recorded

Two local single-agent smoke turns took 5.7s and 4.4s, with 3,893 and 3,949 total
tokens respectively. These totals are not enough to calculate a bill without
input/output breakdowns, applicable rates and service usage.

For historical context, the earlier deployed multi-agent trace
`ee18fb93d34d639e485828b08573974e` recorded four model calls, 11,424 tokens,
35.14 seconds and an Arize model-cost estimate of $0.019899. That estimate is not
an invoice, a current-design cost, or a matched before/after comparison.

## Measurement plan

Record cost per successful answer, including failed turns and retries, alongside
correctness, grounding, scope failures and customer task completion. Measure
p50/p95 time to first useful text and completed response on representative cases.

Count each eligible model call once. Do not add native duplicate spans or parent
aggregates. Track evaluation costs separately from customer inference, including
Braintrust scorer usage once configured and any legacy CLI judge runs.

For model spend, multiply input and billable output tokens by their applicable
rates, including thinking and caching only as billed. Verify current account
rates before budgeting; use provider bills to reconcile estimates. Do not infer
free service from a small demo or scale-to-zero configuration.

For a live experiment, agree cases × repetitions × expected inference and judge
usage first. Preserve outputs so unchanged answers can be regraded without
regenerating them. Deterministic unit checks do not measure billed behaviour;
live smoke tests use cloud services and may write managed session/memory data.

## Operational controls

Use `make rag-status` to inspect the corpus and its regional RAG mode. The
optional local reminder (`bash scripts/rag_cost_check.sh --force`) flags a
provisioned tier or an existing serverless corpus. It stays silent on lookup
failure and covers only the configured corpus and region. Use Billing Reports
for the project-wide check.

Budget alerts, per-user quotas, quality/cost alert thresholds and routine billing
ownership remain release work. Trace delivery does not configure these controls.
See [evaluation](evaluation.md), [observability](observability.md) and
[deployment](deployment.md).
