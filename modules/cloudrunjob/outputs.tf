output "job_name" {
  description = "Name of the deployed Cloud Run job."
  value       = google_cloud_run_v2_job.job.name
}

output "job_id" {
  description = "Full resource ID of the Cloud Run job."
  value       = google_cloud_run_v2_job.job.id
}

output "job_location" {
  description = "Location/region where the job is deployed."
  value       = google_cloud_run_v2_job.job.location
}

output "service_account_email" {
  description = "Email of the service account the job runs as."
  value       = local.service_account_email
}

output "scheduler_job_name" {
  description = "Name of the Cloud Scheduler job (if created)."
  value       = try(google_cloud_scheduler_job.scheduler[0].name, null)
}
