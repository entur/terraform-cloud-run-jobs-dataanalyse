# Terraform Modules for Cloud Run Jobs (Dataanalyse)

Reusable Terraform for **Cloud Run jobs** — batch / run-to-completion workloads
that outgrow the request-bound timeouts of Cloud Functions and Cloud Run
services. Companion to `entur/terraform-functions-dataanalyse` (functions) and
`entur/dataanalyse-workflows` (the CI workflows that build and deploy job images).

## Modules

- [`modules/cloudrunjob`](modules/cloudrunjob/README.md) — a Cloud Run job
  (`google_cloud_run_v2_job`) with optional Cloud Scheduler trigger, sharing the
  `app_id`/`env` interface conventions of the `cloudfunctions` module.

## When to use a job

| Need | Module |
|------|--------|
| HTTP request/response, ≤ 60 min | `terraform-functions-dataanalyse//modules/cloudfunctions` |
| Event-driven (Pub/Sub), ≤ 9 min | `terraform-functions-dataanalyse//modules/cloudfunctions` |
| Batch / run-to-completion, up to 7 days | `cloudrunjob` (here) |

## Deploying job images (CI)

The Terraform module creates the job with a placeholder image; CI builds and
pushes the real image and runs `gcloud run jobs deploy`. Use the reusable
workflow `entur/dataanalyse-workflows/.github/workflows/cloud-run-job-deploy.yml`.
See `PLAN.md` for the overall design and rollout.

## Versioning

Branch-name driven (`fix/*` → patch, else minor) via `auto-tag.yml`; consume with
`@v1` (moving) or a pinned `@vX.Y.Z`.
