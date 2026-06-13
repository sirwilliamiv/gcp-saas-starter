output "secret_id" {
  description = "The Secret Manager secret id (container only; no version is created by this module)."
  value       = google_secret_manager_secret.this.secret_id
}
