variable "project_id" {
  type        = string
  description = "GCP project id that owns the service account."
}

variable "account_id" {
  type        = string
  description = "Service account id (the part before @<project>.iam.gserviceaccount.com)."
}

variable "display_name" {
  type        = string
  description = "Human-readable display name for the service account."
}

variable "roles" {
  type        = list(string)
  default     = []
  description = "Project-level IAM roles to grant to this service account."
}

variable "wif" {
  type = object({
    pool_id      = string
    provider_id  = string
    github_owner = string
    github_repo  = string
    allowed_ref  = optional(string)
  })
  default     = null
  description = "Optional Workload Identity Federation config for GitHub Actions OIDC. When set, creates a pool + GitHub provider and allows the named repo to impersonate this SA. When allowed_ref is set (e.g. refs/heads/main), only workflows running on that git ref can exchange tokens."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Labels applied to supported resources (e.g. the WIF pool has no labels; reserved for future use)."
}
