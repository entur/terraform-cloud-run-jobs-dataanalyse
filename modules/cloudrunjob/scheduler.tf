# Trigger the job on a schedule. A Cloud Run *job* is started by POSTing to the
# Cloud Run Admin API :run endpoint (not the job's own URL — a job has none), so
# we authenticate with oauth_token (calling a Google API directly), unlike the
# cloudfunctions module which uses oidc_token against the function URI.
resource "google_cloud_scheduler_job" "scheduler" {
  count = var.scheduler != null ? 1 : 0

  project          = local.project
  region           = local.location
  name             = "scheduler-${var.job_name}"
  description      = "Scheduler for ${var.job_name} Cloud Run job"
  schedule         = var.scheduler.crontab
  time_zone        = var.scheduler.timezone
  attempt_deadline = "${var.scheduler.attempt_deadline_seconds}s"

  http_target {
    http_method = "POST"
    uri         = "https://${local.location}-run.googleapis.com/apis/run.googleapis.com/v1/namespaces/${local.project}/jobs/${google_cloud_run_v2_job.job.name}:run"

    oauth_token {
      service_account_email = local.service_account_email
    }
  }

  retry_config {
    retry_count          = var.scheduler.retry_count
    min_backoff_duration = "${var.scheduler.backoff_duration_seconds}s"
    max_backoff_duration = "${var.scheduler.backoff_duration_seconds}s"
  }

  depends_on = [google_cloud_run_v2_job.job]
}
