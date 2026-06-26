# Cloud Run Jobs for Dataanalyse — overall plan (DRAFT)

Status 2026-06-26. **Drafts only**, each on its own branch, nothing committed or
pushed. No Terraform applied — existing workspaces/live infra untouched.

## Goal

A first-class, reusable way for dataanalyse data products to run **batch /
run-to-completion** workloads (training, backfills, long ETL) that exceed the
60-minute request ceiling of Cloud Functions / Cloud Run services. Driven by a
real case: `dataproduct-sales-forecasting-insight`'s `prediction-model-train`
already sits at `timeout_sec = 3600` (the gen2 max) and has been fighting OOM.

## Three repos, three roles

| Repo | Role | Draft branch |
|------|------|--------------|
| `terraform-cloud-run-jobs-dataanalyse` (this) | the **module** (`modules/cloudrunjob`) + its CI | `cloud-run-job-module-draft` |
| `dataanalyse-workflows` | reusable **CI workflows** to build+push the image and `gcloud run jobs deploy` | `cloud-run-job-workflow-draft` |
| `dataproduct-sales-forecasting-insight` | first **consumer** (train job) | `cloud-run-service-draft` |

## Why a separate repo (decided)

Considered adding `modules/cloudrunjob` to `terraform-functions-dataanalyse`
alongside `cloudfunctions`. Chose a dedicated repo because the name "functions"
would misdescribe jobs and we expect job-specific tooling (image build/deploy
workflow, longer-running semantics) to evolve independently. The module still
**mirrors the cloudfunctions interface** (`app_id`/`env`, internal `module
"init"`, `job_config`/`scheduler`/`labels`) so consumers learn one convention.

## Design choices carried from the working reference (`paxcount`)

- **Image/CI handshake:** job created with a public placeholder image;
  `lifecycle.ignore_changes` on `image`/`client`/`client_version` so
  `gcloud run jobs deploy` in CI doesn't fight Terraform.
- **Scheduler** triggers the Cloud Run Admin API `:run` endpoint with
  `oauth_token` (calling a Google API directly), not the job URL.
- **Interface parity** with `cloudfunctions`: `gsm_secrets` uses the identical
  `{ secret_id = "ENV_NAME" }` mapping; `scheduler` object has the same fields.

## Permissions model (the CLI + GitHub combination)

Four sources, documented in `modules/cloudrunjob/PERMISSIONS.md`:
1. **Module (TF):** secret `secretAccessor`, job `run.invoker`.
2. **Consumer TF (`iam.tf`):** CI SA build/deploy roles + Cloud Build default SA
   `builder` + API enablement.
3. **GitHub/Entur platform:** CI identity via `.entur` `GitHubActions` manifest →
   `CI_SERVICE_ACCOUNT` / `CI_WORKLOAD_IDENTITY_PROVIDER`.
4. **gcloud CLI out-of-band — MUST TRACK:** cross-project grants (e.g. BigQuery in
   another project). Not in TF state; record in `PERMISSIONS.md` and in the
   consumer's `cloud-run/CLI_PERMISSIONS.md`.

## Workspaces / not disturbing live work

- The module repo holds no state; it affects nothing until a consumer references
  a tag.
- The consumer wires the job **additively** (parallel to the existing function);
  no live resource is renamed or destroyed in this draft.
- `dataanalyse-workflows` apply jobs run per-`environment` (= workspace) only on
  the consumer's real push to `main`. Nothing here is pushed, so nothing applies.

## Rollout order (none executed yet)

1. Merge + tag the module repo (`v1`).
2. Merge the new reusable workflows in `dataanalyse-workflows` (tag `v1` line).
3. In the consumer: add CI SA roles (consumer `iam.tf`), apply the out-of-band
   CLI grant, wire `cloud-run-job-deploy.yml`, point the module `source` at the
   tag, `terraform apply` the job (parallel to the function), deploy image,
   trigger once, verify the artifact lands in GCS.
4. Only then retire the old `prediction-model-train` function in a follow-up.

## Open decisions

1. Module provider floor `>=4.47.0` (matches cloudfunctions) vs `>=5.x` (better
   `google_cloud_run_v2_job` support). Currently `>=4.47.0`.
2. Job naming prefix convention — mirror whatever `cloudfunctions` ultimately
   does (currently passes `job_name` through verbatim).
3. Whether `cloud-run-job-deploy.yml` should also run `terraform apply`, or stay
   image-only and compose with the existing terraform apply workflow (current
   draft: image-only, composes).
