# Grant the job SA read access to each secret it consumes. The secrets must
# already exist; secret creation and any cross-project IAM are handled outside
# this module (see PERMISSIONS.md).
resource "google_secret_manager_secret_iam_member" "secret_accessor" {
  for_each = var.job_config.gsm_secrets

  project   = local.project
  secret_id = each.key # the map key is the gsm secret id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${local.service_account_email}"
}
