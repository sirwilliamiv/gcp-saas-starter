output "project_id" {
  description = "The project id targeted by this module."
  value       = var.create_project ? google_project.this[0].project_id : var.project_id
}

output "project_number" {
  description = "The numeric project number (used by billing budget filters)."
  value       = var.create_project ? google_project.this[0].number : data.google_project.existing[0].number
}
