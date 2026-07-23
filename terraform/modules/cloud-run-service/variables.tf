variable "project_id" {
  type        = string
  description = "GCP project id that hosts the Cloud Run service."
}

variable "region" {
  type        = string
  description = "Region for the Cloud Run service (e.g. us-central1)."
}

variable "service_name" {
  type        = string
  description = "Cloud Run service name (e.g. demo-app-api)."
}

variable "image" {
  type        = string
  description = "Fully-qualified container image (Artifact Registry path)."
}

variable "port" {
  type        = number
  description = "Container port the service listens on (api 8080, web 3000)."
}

variable "cpu" {
  type        = string
  default     = "1"
  description = "CPU limit for the container."
}

variable "memory" {
  type        = string
  default     = "512Mi"
  description = "Memory limit for the container."
}

variable "min_instances" {
  type        = number
  description = "Minimum instance count (prod 1; dev/staging 0)."
}

variable "max_instances" {
  type        = number
  default     = 4
  description = "Maximum instance count."
}

variable "concurrency" {
  type        = number
  default     = 80
  description = "Max concurrent requests per instance."
}

variable "timeout_seconds" {
  type        = number
  default     = 300
  description = "Request timeout in seconds."
}

variable "allow_unauthenticated" {
  type        = bool
  default     = true
  description = "When true, grants roles/run.invoker to allUsers."
}

variable "service_account_email" {
  type        = string
  description = "Runtime service account email for the Cloud Run service."
}

variable "env" {
  type        = map(string)
  default     = {}
  description = "Plaintext environment variables (name => value). Never put secret values here."
}

variable "secrets" {
  type = map(object({
    secret  = string
    version = optional(string, "latest")
  }))
  default     = {}
  description = "Secret env vars (ENV_VAR => { secret = Secret Manager secret_id, version = pin or \"latest\" }). Pin versions in prod for deterministic rollback."
}

variable "streaming" {
  type        = bool
  default     = false
  description = "When true, uses gen2 execution environment + session affinity for long-lived/streaming responses."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Labels applied to the Cloud Run service."
}
