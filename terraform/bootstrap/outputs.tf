output "project_ids" {
  description = "Per-env project ids."
  value       = { for env in local.envs : env => module.project[env].project_id }
}

output "state_buckets" {
  description = "Per-env Terraform state bucket names."
  value       = { for env in local.envs : env => module.state_backend[env].bucket_name }
}

output "registry_hosts" {
  description = "Per-env Artifact Registry Docker hosts."
  value       = { for env in local.envs : env => module.artifact_registry[env].registry_host }
}

output "runtime_sa_emails" {
  description = "Per-env Cloud Run runtime (api) service account emails."
  value       = { for env in local.envs : env => module.runtime_sa[env].email }
}

output "web_runtime_sa_emails" {
  description = "Per-env Cloud Run web runtime service account emails."
  value       = { for env in local.envs : env => module.web_runtime_sa[env].email }
}

output "deploy_sa_emails" {
  description = "Per-env CI deploy service account emails."
  value       = { for env in local.envs : env => module.deploy_sa[env].email }
}

output "deploy_wif_providers" {
  description = "Per-env Workload Identity Federation provider resource names for the deploy SA."
  value       = { for env in local.envs : env => module.deploy_sa[env].wif_provider }
}
