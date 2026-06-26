# Instantiate Entur init internally from app_id + env, exactly like the
# cloudfunctions module. Consumers pass app_id + env and never deal with the
# init object shape themselves.
module "init" {
  source      = "github.com/entur/terraform-google-init//modules/init?ref=v1"
  app_id      = var.app_id
  environment = var.env
}
