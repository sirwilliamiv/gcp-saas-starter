# Remote state in the per-env GCS bucket provisioned by terraform/bootstrap.
# Bucket name is "<project_prefix>-prod-tfstate". It is intentionally left
# blank here so `tofu validate -backend=false` works without a configured
# bucket; supply it at init via a backend config file or -backend-config:
#
#   tofu init -backend-config="bucket=<project_prefix>-prod-tfstate"
#
# or create backend.hcl with:  bucket = "<project_prefix>-prod-tfstate"
# and run:  tofu init -backend-config=backend.hcl
terraform {
  backend "gcs" {
    prefix = "envs/prod"
  }
}
