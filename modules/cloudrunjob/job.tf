# Cloud Run job (gen2 execution model). Unlike a Cloud Function / Cloud Run
# service, a job is run-to-completion and is NOT bound by the 60-minute request
# timeout — a task may run up to 7 days (see job_config.timeout_seconds).
resource "google_cloud_run_v2_job" "job" {
  name                = var.job_name
  location            = local.location
  project             = local.project
  deletion_protection = false
  labels              = local.labels

  template {
    task_count  = var.job_config.task_count
    parallelism = var.job_config.parallelism

    template {
      service_account = local.service_account_email
      timeout         = "${var.job_config.timeout_seconds}s"
      max_retries     = var.job_config.max_retries

      containers {
        image = var.job_config.image

        resources {
          limits = {
            cpu    = var.job_config.cpu
            memory = var.job_config.memory
          }
        }

        dynamic "env" {
          for_each = var.job_config.environment_variables
          content {
            name  = env.key
            value = env.value
          }
        }

        # gsm_secrets: { <gsm_secret_id> = "ENV_VAR_NAME" } — same semantics as
        # the cloudfunctions module's gsm_secrets.
        dynamic "env" {
          for_each = var.job_config.gsm_secrets
          content {
            name = env.value
            value_source {
              secret_key_ref {
                secret  = env.key
                version = "latest"
              }
            }
          }
        }
      }
    }
  }

  # CI deploys the container image via `gcloud run jobs deploy`. Ignore the fields
  # gcloud stamps on the resource so Terraform does not fight CI.
  lifecycle {
    ignore_changes = [
      template[0].template[0].containers[0].image,
      client,
      client_version,
    ]
  }
}

# Allow the job's service account to execute the job.
resource "google_cloud_run_v2_job_iam_member" "invoker" {
  project  = google_cloud_run_v2_job.job.project
  location = google_cloud_run_v2_job.job.location
  name     = google_cloud_run_v2_job.job.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${local.service_account_email}"
}
