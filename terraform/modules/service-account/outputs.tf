output "email" {
  description = "The email of the created service account."
  value       = google_service_account.this.email
}

output "wif_provider" {
  description = "The full resource name of the GitHub OIDC Workload Identity Pool Provider (null when wif is not configured)."
  value       = var.wif == null ? null : google_iam_workload_identity_pool_provider.github[0].name
}
