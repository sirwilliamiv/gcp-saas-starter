output "repository_id" {
  description = "The Artifact Registry repository id."
  value       = google_artifact_registry_repository.this.repository_id
}

output "registry_host" {
  description = "The Docker registry host for this repository's region."
  value       = "${var.location}-docker.pkg.dev"
}
