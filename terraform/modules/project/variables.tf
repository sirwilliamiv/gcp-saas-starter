variable "project_id" {
  type        = string
  description = "GCP project id to target (or create when create_project=true)."
}

variable "create_project" {
  type        = bool
  default     = false
  description = "When true, create the google_project resource; otherwise only enable APIs on the existing project."
}

variable "org_id" {
  type        = string
  default     = null
  description = "Organization id (mutually exclusive with folder_id). Only used when create_project=true."
}

variable "folder_id" {
  type        = string
  default     = null
  description = "Folder id (mutually exclusive with org_id). Only used when create_project=true."
}

variable "billing_account" {
  type        = string
  description = "Billing account id to associate with the project."
}

variable "app" {
  type        = string
  description = "Application name (kebab)."
}

variable "env" {
  type        = string
  description = "Environment: dev | staging | prod."
}

variable "owner" {
  type        = string
  description = "Owner label value."
}

variable "activate_apis" {
  type        = list(string)
  default     = []
  description = "List of Google API service identifiers to enable on the project."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Additional labels merged onto the standard label set."
}
