variable "project_id" {
  type        = string
  description = "GCP project id that owns the secret."
}

variable "secret_id" {
  type        = string
  description = "Secret Manager secret id (e.g. demo-app-database-url). CONTAINER ONLY — values are managed out-of-band."
}

variable "accessor_sa_email" {
  type        = string
  description = "Service account email granted roles/secretmanager.secretAccessor on this secret."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Labels applied to the secret container."
}
