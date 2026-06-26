# ---------------------------------------------------------------------------------------------------------------------
# REQUIRED PARAMETERS
# ---------------------------------------------------------------------------------------------------------------------

variable "app_id" {
  description = "Entur app_id"
  type        = string
}

variable "env" {
  description = "Environment prd|dev|tst"
  type        = string
}

variable "job_name" {
  description = "Name of the Cloud Run job."
  type        = string
}

# ---------------------------------------------------------------------------------------------------------------------
# OPTIONAL PARAMETERS
# ---------------------------------------------------------------------------------------------------------------------

variable "job_config" {
  description = "Cloud Run job configuration: image, resources, retries, environment variables and secrets."
  type = object({
    # Container image. Defaults to a public placeholder so Terraform can create
    # the job before the real image exists; CI (`gcloud run jobs deploy`) sets the
    # real image and the module ignores subsequent image drift (see job.tf).
    image = optional(string, "us-docker.pkg.dev/cloudrun/container/hello")

    # Per-task resources.
    cpu    = optional(string, "1")
    memory = optional(string, "512Mi")

    # Run-to-completion controls. timeout_seconds accepts up to 604800 (7 days) —
    # the whole point of a job over a request-bound function/service.
    timeout_seconds = optional(number, 600)
    task_count      = optional(number, 1)
    parallelism     = optional(number, 0)
    max_retries     = optional(number, 3)

    description = optional(string, "Cloud Run job deployed via Terraform")

    # Plain env vars: { ENV_NAME = "value" }
    environment_variables = optional(map(string), {})

    # Secret env vars, same semantics as the cloudfunctions module:
    #   { <gsm_secret_id> = "ENV_VAR_NAME" }
    # The job SA is granted secretAccessor on each secret (see iam.tf).
    gsm_secrets = optional(map(string), {})
  })
  default = {}

  validation {
    condition     = var.job_config.timeout_seconds >= 1 && var.job_config.timeout_seconds <= 604800
    error_message = "job_config.timeout_seconds must be between 1 and 604800 (7 days), the Cloud Run job maximum."
  }
}

variable "scheduler" {
  description = "Cloud Scheduler configuration that triggers the job. Set to null to deploy the job without a schedule."
  type = object({
    crontab                  = string
    timezone                 = optional(string, "Europe/Oslo")
    retry_count              = optional(number, 2)
    backoff_duration_seconds = optional(number, 300)
    attempt_deadline_seconds = optional(number, 1800)
  })
  default = null
}

variable "location" {
  description = "GCP region/location for the job and scheduler."
  type        = string
  default     = "europe-west1"
}

variable "labels" {
  description = "Additional labels to be applied to all resources."
  type        = map(string)
  default     = {}
}
