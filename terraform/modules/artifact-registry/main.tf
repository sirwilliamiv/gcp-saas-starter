resource "google_artifact_registry_repository" "this" {
  project       = var.project_id
  location      = var.location
  repository_id = var.repository_id
  format        = "DOCKER"
  description   = "Container images for ${var.repository_id} (managed by gcp-saas-starter)."

  labels = var.labels
}
