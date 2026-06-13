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
  # To migrate bootstrap state into GCS after the buckets exist, add a backend
  # block like the following and run `tofu init -migrate-state`:
  #
  #   backend "gcs" {
  #     bucket = "<project_prefix>-dev-tfstate"
  #     prefix = "bootstrap"
  #   }
  backend "local" {}
}
