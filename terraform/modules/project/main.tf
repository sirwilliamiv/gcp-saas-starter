locals {
  labels = merge(
    {
      app        = var.app
      env        = var.env
      owner      = lower(replace(replace(var.owner, "@", "_"), ".", "_"))
      managed_by = "gcp-saas-starter"
    },
    var.labels,
  )
}

resource "google_project" "this" {
  count = var.create_project ? 1 : 0

  name            = var.project_id
  project_id      = var.project_id
  org_id          = var.org_id
  folder_id       = var.folder_id
  billing_account = var.billing_account
  labels          = local.labels

  lifecycle {
    prevent_destroy = true
  }
}

# Existing-project mode still needs the project number (for billing budgets).
data "google_project" "existing" {
  count = var.create_project ? 0 : 1

  project_id = var.project_id
}

resource "google_project_service" "this" {
  for_each = toset(var.activate_apis)

  project = var.create_project ? google_project.this[0].project_id : var.project_id
  service = each.value

  disable_on_destroy = false
}
