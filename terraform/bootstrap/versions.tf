terraform {
  required_version = ">= 1.5"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }

  # Bootstrap uses LOCAL state to avoid a chicken-and-egg problem: it is the
  # config that CREATES the per-env tfstate buckets, so it cannot store its own
  # state in a bucket that does not yet exist.
  #
  # IMPORTANT: migrate to GCS immediately after the FIRST apply (local state
  # here owns all projects/IAM/WIF — do not leave it on one laptop):
  #
  #   make bootstrap-migrate-state BUCKET=<project_prefix>-dev-tfstate
  #
  # That writes backend_override.tf (commit it) and runs init -migrate-state.
  backend "local" {}
}
