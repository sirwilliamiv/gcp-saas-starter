variable "project_id" {
  type        = string
  description = "GCP project id that owns the Artifact Registry repository."
}

variable "location" {
  type        = string
  description = "Region for the Artifact Registry repository (e.g. us-central1)."
}

variable "repository_id" {
  type        = string
  default     = "app"
  description = "Repository id (the path segment after the project)."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Labels applied to the repository."
}
