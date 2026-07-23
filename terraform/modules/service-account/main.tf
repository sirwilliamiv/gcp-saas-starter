resource "google_service_account" "this" {
  project      = var.project_id
  account_id   = var.account_id
  display_name = var.display_name
}

resource "google_project_iam_member" "roles" {
  for_each = toset(var.roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.this.email}"
}

# --- Workload Identity Federation (GitHub Actions OIDC) ---

resource "google_iam_workload_identity_pool" "this" {
  count = var.wif == null ? 0 : 1

  project                   = var.project_id
  workload_identity_pool_id = var.wif.pool_id
  display_name              = var.wif.pool_id
  description               = "Workload Identity Pool for GitHub Actions (managed by gcp-saas-starter)."
}

resource "google_iam_workload_identity_pool_provider" "github" {
  count = var.wif == null ? 0 : 1

  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.this[0].workload_identity_pool_id
  workload_identity_pool_provider_id = var.wif.provider_id
  display_name                       = var.wif.provider_id
  description                        = "GitHub OIDC provider (managed by gcp-saas-starter)."

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  # Repo match always; ref match only when allowed_ref is set (prod pins to
  # refs/heads/main so PR/branch workflows cannot impersonate the deploy SA).
  attribute_condition = join(" && ", compact([
    "assertion.repository == \"${var.wif.github_owner}/${var.wif.github_repo}\"",
    var.wif.allowed_ref == null ? "" : "assertion.ref == \"${var.wif.allowed_ref}\"",
  ]))

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account_iam_member" "wif_impersonation" {
  count = var.wif == null ? 0 : 1

  service_account_id = google_service_account.this.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.this[0].name}/attribute.repository/${var.wif.github_owner}/${var.wif.github_repo}"
}
