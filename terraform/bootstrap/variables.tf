variable "project_prefix" {
  type        = string
  description = "GCP project id prefix. Per-env project ids are <project_prefix>-<env>."
}

variable "create_projects" {
  type        = bool
  default     = false
  description = "When true, create the per-env GCP projects; otherwise only enable APIs on existing projects."
}

variable "org_id" {
  type        = string
  default     = null
  description = "Organization id (mutually exclusive with folder_id). Only used when create_projects=true."
}

variable "folder_id" {
  type        = string
  default     = null
  description = "Folder id (mutually exclusive with org_id). Only used when create_projects=true."
}

variable "billing_account" {
  type        = string
  description = "Billing account id to associate with created projects."
}

variable "owner" {
  type        = string
  description = "Owner label value applied to every resource."
}

variable "region" {
  type        = string
  default     = "us-central1"
  description = "Default region for regional resources (Artifact Registry, etc.)."
}

variable "github_owner" {
  type        = string
  description = "GitHub org/user that owns the repo (for Workload Identity Federation)."
}

variable "github_repo" {
  type        = string
  description = "GitHub repository name (for Workload Identity Federation)."
}

variable "app" {
  type        = string
  description = "Application name (kebab). Used in service/secret/label names."
}

variable "budget_amount_usd" {
  type        = number
  default     = 0
  description = "Monthly budget (USD) per env project, alerting billing admins at 50/90/100%. 0 disables budgets."
}
