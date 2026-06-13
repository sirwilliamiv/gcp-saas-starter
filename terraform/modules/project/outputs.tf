output "project_id" {
  description = "The project id targeted by this module."
  value       = var.create_project ? google_project.this[0].project_id : var.project_id
}
