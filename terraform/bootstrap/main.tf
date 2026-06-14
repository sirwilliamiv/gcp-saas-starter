###############################################################################
# Bootstrap: provisions per-env GCP projects (optional), state buckets,
# Artifact Registry, runtime + deploy service accounts (with WIF), and the
# Secret Manager secret CONTAINERS (never versions/values).
#
# Phase 1 ONLY. No console, budgets, billing export, ops actions, PubSub,
# Scheduler, KMS, Twilio/Resend, Recommender, or Neon automation.
###############################################################################

locals {
  envs = ["dev", "staging", "prod"]

  # Standard label set on every resource: { app, env, owner, managed_by }.
  # `env` is merged per-resource below; the base set carries app/owner/managed_by.
  base_labels = {
    app        = var.app
    owner      = lower(replace(replace(var.owner, "@", "_"), ".", "_"))
    managed_by = "gcp-saas-starter"
  }

  # APIs enabled on every env project.
  activate_apis = [
    "run.googleapis.com",
    "cloudbuild.googleapis.com",
    "artifactregistry.googleapis.com",
    "secretmanager.googleapis.com",
    "iam.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
  ]

  # Standard secret containers (keys only — values live in 1Password).
  secret_keys = [
    "database-url",
    "database-direct-url",
    "session-secret",
  ]

  # Flattened map of env+key => { env, key } for the secret module for_each.
  secrets = {
    for pair in flatten([
      for env in local.envs : [
        for key in local.secret_keys : {
          env = env
          key = key
        }
      ]
    ]) : "${pair.env}-${pair.key}" => pair
  }
}

provider "google" {
  region = var.region
}

###############################################################################
# Per-env project (create or enable-APIs-only)
###############################################################################
module "project" {
  source   = "../modules/project"
  for_each = toset(local.envs)

  project_id      = "${var.project_prefix}-${each.value}"
  create_project  = var.create_projects
  org_id          = var.org_id
  folder_id       = var.folder_id
  billing_account = var.billing_account
  app             = var.app
  env             = each.value
  owner           = var.owner
  activate_apis   = local.activate_apis
  labels          = merge(local.base_labels, { env = each.value })
}

###############################################################################
# Per-env Terraform state bucket
###############################################################################
module "state_backend" {
  source   = "../modules/state-backend"
  for_each = toset(local.envs)

  project_id  = module.project[each.value].project_id
  bucket_name = "${var.project_prefix}-${each.value}-tfstate"
  labels      = merge(local.base_labels, { env = each.value })
}

###############################################################################
# Per-env Artifact Registry repository (repo id = "app")
###############################################################################
module "artifact_registry" {
  source   = "../modules/artifact-registry"
  for_each = toset(local.envs)

  project_id    = module.project[each.value].project_id
  location      = var.region
  repository_id = "app"
  labels        = merge(local.base_labels, { env = each.value })
}

###############################################################################
# Runtime service account: <app>-run
# Cloud Run identity; needs to read secrets at runtime.
###############################################################################
module "runtime_sa" {
  source   = "../modules/service-account"
  for_each = toset(local.envs)

  project_id   = module.project[each.value].project_id
  account_id   = "${var.app}-run"
  display_name = "${var.app} Cloud Run runtime (${each.value})"
  roles = [
    "roles/run.invoker",
    "roles/secretmanager.secretAccessor",
  ]
  labels = merge(local.base_labels, { env = each.value })
}

###############################################################################
# Deploy service account: <app>-deploy
# CI identity (Workload Identity Federation from GitHub Actions).
###############################################################################
module "deploy_sa" {
  source   = "../modules/service-account"
  for_each = toset(local.envs)

  project_id   = module.project[each.value].project_id
  account_id   = "${var.app}-deploy"
  display_name = "${var.app} CI deployer (${each.value})"
  roles = [
    "roles/run.admin",
    "roles/artifactregistry.writer",
    "roles/cloudbuild.builds.editor",
    "roles/iam.serviceAccountUser",
    "roles/secretmanager.secretAccessor",
  ]
  wif = {
    pool_id      = "${var.app}-gh-pool"
    provider_id  = "${var.app}-gh-provider"
    github_owner = var.github_owner
    github_repo  = var.github_repo
  }
  labels = merge(local.base_labels, { env = each.value })
}

###############################################################################
# Secret containers (NO versions/values) + accessor IAM for runtime SA.
# Names: <app>-<key> e.g. demo-app-database-url
###############################################################################
module "secret" {
  source   = "../modules/secret"
  for_each = local.secrets

  project_id        = module.project[each.value.env].project_id
  secret_id         = "${var.app}-${each.value.key}"
  accessor_sa_email = module.runtime_sa[each.value.env].email
  labels            = merge(local.base_labels, { env = each.value.env })
}
