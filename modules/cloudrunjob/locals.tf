locals {
  labels                = merge(module.init.labels, var.labels)
  service_account_email = module.init.service_accounts.default.email
  project               = module.init.app.project_id
  location              = var.location
}
