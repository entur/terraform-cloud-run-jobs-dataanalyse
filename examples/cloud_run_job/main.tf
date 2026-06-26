# Example: a scheduled, long-running Cloud Run job.
# Mirrors the style of the cloudfunctions module examples — app_id + env in,
# the module wires init/SA/labels internally.

variable "env" {
  type    = string
  default = "tst"
}

module "example_job" {
  source = "../../modules/cloudrunjob"

  app_id   = "sales"
  env      = var.env
  job_name = "example-batch-job"

  job_config = {
    cpu             = "2"
    memory          = "2Gi"
    timeout_seconds = 7200
    max_retries     = 1
    environment_variables = {
      BQ_PROJECT = "ent-data-sales-int-${var.env}"
    }
  }

  scheduler = {
    crontab = "0 5 * * 1-5"
  }
}

output "job_name" {
  value = module.example_job.job_name
}
