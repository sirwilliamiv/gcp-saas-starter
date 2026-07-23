###############################################################################
# Per-env Cloud Run services (api + web). Phase 1 ONLY.
#
# Secrets are wired by REFERENCE to the Secret Manager containers created in
# terraform/bootstrap. This config never sees secret values.
###############################################################################

locals {
  labels = {
    app        = var.app
    env        = var.env
    owner      = lower(replace(replace(var.owner, "@", "_"), ".", "_"))
    managed_by = "gcp-saas-starter"
  }

  # ENV_VAR => { secret, version }. version defaults to "latest"; pin an
  # explicit version number for deterministic rollback.
  api_secrets = {
    DATABASE_URL        = { secret = "${var.app}-database-url" }
    DATABASE_DIRECT_URL = { secret = "${var.app}-database-direct-url" }
    SESSION_SECRET      = { secret = "${var.app}-session-secret" }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

module "api" {
  source = "../../modules/cloud-run-service"

  project_id            = var.project_id
  region                = var.region
  service_name          = "${var.app}-api"
  image                 = var.api_image
  port                  = 8080
  min_instances         = var.min_instances
  max_instances         = var.max_instances
  service_account_email = var.runtime_service_account_email
  allow_unauthenticated = var.allow_unauthenticated_api

  env = {
    NODE_ENV = "production"
    APP_ENV  = var.env
  }
  secrets = local.api_secrets

  labels = local.labels
}

module "web" {
  source = "../../modules/cloud-run-service"

  project_id            = var.project_id
  region                = var.region
  service_name          = "${var.app}-web"
  image                 = var.web_image
  port                  = 3000
  min_instances         = var.min_instances
  max_instances         = var.max_instances
  service_account_email = var.web_runtime_service_account_email
  allow_unauthenticated = var.allow_unauthenticated_web

  env = {
    NODE_ENV            = "production"
    APP_ENV             = var.env
    NEXT_PUBLIC_API_URL = var.web_public_api_url != "" ? var.web_public_api_url : module.api.url
  }
  secrets = {}

  labels = local.labels
}

###############################################################################
# Uptime checks + email alerting. Disabled when alert_email = "".
###############################################################################
module "ops" {
  count  = var.alert_email != "" ? 1 : 0
  source = "../../modules/ops"

  project_id  = var.project_id
  name_prefix = "${var.app}-${var.env}"
  alert_email = var.alert_email

  checks = {
    api = {
      host = replace(module.api.url, "https://", "")
      path = "/readyz"
    }
    web = {
      host = replace(module.web.url, "https://", "")
      path = "/"
    }
  }

  labels = local.labels
}
