# Remote state in the per-env GCS bucket provisioned by terraform/bootstrap.
# Bucket name is "<project_prefix>-staging-tfstate". It is intentionally left
# blank here so `tofu validate -backend=false` works without a configured
# bucket; supply it at init via a backend config file or -backend-config:
#
#   tofu init -backend-config="bucket=<project_prefix>-staging-tfstate"
#
# or create backend.hcl with:  bucket = "<project_prefix>-staging-tfstate"
# and run:  tofu init -backend-config=backend.hcl
terraform {
  backend "gcs" {
    prefix = "envs/staging"
  }
}
