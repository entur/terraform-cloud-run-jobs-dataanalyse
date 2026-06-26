# Cloud Run Job module (`cloudrunjob`)

A reusable Cloud Run **job** (`google_cloud_run_v2_job`), optionally triggered by
Cloud Scheduler. Sibling to the `cloudfunctions` module in
`entur/terraform-functions-dataanalyse`, and shares its interface conventions:
you pass `app_id` + `env` and the module instantiates `terraform-google-init`
internally — no `init` object plumbing for the consumer.

## When to use this vs. `cloudfunctions`

| Need | Use |
|------|-----|
| HTTP request/response, ≤ 60 min | `cloudfunctions` (2nd gen, HTTP) |
| Event-driven (Pub/Sub), ≤ 9 min | `cloudfunctions` (pubsub_trigger) |
| Batch / run-to-completion, **up to 7 days** | `cloudrunjob` (this module) |

A job is not bound by the 60-minute request timeout because nothing waits on an
HTTP response. `job_config.timeout_seconds` accepts up to `604800` (7 days).

## Prerequisites (provisioned once per project)

- An **Artifact Registry** Docker repo for the job images (e.g.
  `cloud-run-source-deploy`). It is shared per project across all jobs and is
  **not** created by this module — nor, in practice, by the consumer's dataform
  Terraform: the deploy service account does not (and should not need to) hold
  `artifactregistry.repositories.create`. Have a project admin create it once:

  ```bash
  gcloud artifacts repositories create cloud-run-source-deploy \
    --repository-format=docker --location=europe-west1 --project=<project>
  ```

  Terraform applies cleanly without it because the job runs on the placeholder
  image until CI pushes the first real image. See
  `dataproduct-examples-insight/terraform/examples_cloudrunjob.tf` for a
  consumer that wires the module this way.
- APIs enabled in the project: `run`, `cloudscheduler`, `artifactregistry`,
  `cloudbuild` (+ `secretmanager` if using `gsm_secrets`).

## Image / CI handshake

The job is created with a public placeholder image. CI pushes the real image and
runs `gcloud run jobs deploy`, which stamps the image onto the resource. The
module sets `lifecycle.ignore_changes` on the image (and the `client` /
`client_version` fields gcloud writes) so Terraform and CI do not fight. The
reusable build/deploy workflow lives in `entur/dataanalyse-workflows`
(`cloud-run-job-deploy.yml`).

## Usage

```hcl
module "train_job" {
  source = "github.com/entur/terraform-cloud-run-jobs-dataanalyse//modules/cloudrunjob?ref=v1"

  app_id   = "sales"
  env      = var.env
  job_name = "prediction-model-train-job"
  labels   = local.resource_labels

  job_config = {
    cpu             = "8"
    memory          = "16Gi"
    timeout_seconds = 7200 # beyond the 3600s function ceiling; up to 604800
    max_retries     = 0
    environment_variables = {
      BQ_PROJECT       = "ent-data-sales-int-${var.env}"
      GCS_MODEL_BUCKET = "ent-sales-model-artifacts-${var.env}"
    }
    # gsm_secrets = { MY_SECRET_ID = "MY_ENV_VAR" }  # job SA gets secretAccessor
  }

  scheduler = {
    crontab = "0 6 1 * *"
  }
}
```

## Inputs (summary)

| Name | Type | Default | Notes |
|------|------|---------|-------|
| `app_id` | string | — | Entur app_id |
| `env` | string | — | `dev`/`tst`/`prd` |
| `job_name` | string | — | Cloud Run job name |
| `job_config` | object | `{}` | image, cpu, memory, timeout_seconds (≤604800), task_count, parallelism, max_retries, environment_variables, gsm_secrets |
| `scheduler` | object | `null` | crontab + retry/backoff/deadline; `null` = no schedule |
| `location` | string | `europe-west1` | region for job + scheduler |
| `labels` | map(string) | `{}` | merged over init labels |

## Outputs

`job_name`, `job_id`, `job_location`, `service_account_email`, `scheduler_job_name`.

## Permissions

This module grants only what it can safely own (per-secret `secretAccessor` and
`run.invoker` on the job). Other grants are made by CI/the platform or directly
via the gcloud CLI — see [PERMISSIONS.md](./PERMISSIONS.md).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >=1.4.0 |
| <a name="requirement_google"></a> [google](#requirement\_google) | >=4.47.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_google"></a> [google](#provider\_google) | >=4.47.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_init"></a> [init](#module\_init) | github.com/entur/terraform-google-init//modules/init | v1 |

## Resources

| Name | Type |
|------|------|
| [google_cloud_run_v2_job.job](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_run_v2_job) | resource |
| [google_cloud_run_v2_job_iam_member.invoker](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_run_v2_job_iam_member) | resource |
| [google_cloud_scheduler_job.scheduler](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/cloud_scheduler_job) | resource |
| [google_secret_manager_secret_iam_member.secret_accessor](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/secret_manager_secret_iam_member) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_app_id"></a> [app\_id](#input\_app\_id) | Entur app\_id | `string` | n/a | yes |
| <a name="input_env"></a> [env](#input\_env) | Environment prd\|dev\|tst | `string` | n/a | yes |
| <a name="input_job_config"></a> [job\_config](#input\_job\_config) | Cloud Run job configuration: image, resources, retries, environment variables and secrets. | <pre>object({<br/>    # Container image. Defaults to a public placeholder so Terraform can create<br/>    # the job before the real image exists; CI (`gcloud run jobs deploy`) sets the<br/>    # real image and the module ignores subsequent image drift (see job.tf).<br/>    image = optional(string, "us-docker.pkg.dev/cloudrun/container/hello")<br/><br/>    # Per-task resources.<br/>    cpu    = optional(string, "1")<br/>    memory = optional(string, "512Mi")<br/><br/>    # Run-to-completion controls. timeout_seconds accepts up to 604800 (7 days) —<br/>    # the whole point of a job over a request-bound function/service.<br/>    timeout_seconds = optional(number, 600)<br/>    task_count      = optional(number, 1)<br/>    parallelism     = optional(number, 0)<br/>    max_retries     = optional(number, 3)<br/><br/>    description = optional(string, "Cloud Run job deployed via Terraform")<br/><br/>    # Plain env vars: { ENV_NAME = "value" }<br/>    environment_variables = optional(map(string), {})<br/><br/>    # Secret env vars, same semantics as the cloudfunctions module:<br/>    #   { <gsm_secret_id> = "ENV_VAR_NAME" }<br/>    # The job SA is granted secretAccessor on each secret (see iam.tf).<br/>    gsm_secrets = optional(map(string), {})<br/>  })</pre> | `{}` | no |
| <a name="input_job_name"></a> [job\_name](#input\_job\_name) | Name of the Cloud Run job. | `string` | n/a | yes |
| <a name="input_labels"></a> [labels](#input\_labels) | Additional labels to be applied to all resources. | `map(string)` | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | GCP region/location for the job and scheduler. | `string` | `"europe-west1"` | no |
| <a name="input_scheduler"></a> [scheduler](#input\_scheduler) | Cloud Scheduler configuration that triggers the job. Set to null to deploy the job without a schedule. | <pre>object({<br/>    crontab                  = string<br/>    timezone                 = optional(string, "Europe/Oslo")<br/>    retry_count              = optional(number, 2)<br/>    backoff_duration_seconds = optional(number, 300)<br/>    attempt_deadline_seconds = optional(number, 1800)<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_job_id"></a> [job\_id](#output\_job\_id) | Full resource ID of the Cloud Run job. |
| <a name="output_job_location"></a> [job\_location](#output\_job\_location) | Location/region where the job is deployed. |
| <a name="output_job_name"></a> [job\_name](#output\_job\_name) | Name of the deployed Cloud Run job. |
| <a name="output_scheduler_job_name"></a> [scheduler\_job\_name](#output\_scheduler\_job\_name) | Name of the Cloud Scheduler job (if created). |
| <a name="output_service_account_email"></a> [service\_account\_email](#output\_service\_account\_email) | Email of the service account the job runs as. |
<!-- END_TF_DOCS -->