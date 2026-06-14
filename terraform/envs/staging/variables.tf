variable "project_id" {
  type        = string
  description = "GCP project id for this environment (e.g. <project_prefix>-dev)."
}

variable "region" {
  type        = string
  default     = "us-central1"
  description = "Region for Cloud Run services."
}

variable "app" {
  type        = string
  description = "Application name (kebab). Used in service/secret/label names."
}

variable "env" {
  type        = string
  description = "Environment name (dev | staging | prod)."
}

variable "owner" {
  type        = string
  description = "Owner label value."
}

variable "runtime_service_account_email" {
  type        = string
  description = "Email of the Cloud Run runtime service account (<app>-run@...), from bootstrap output."
}

variable "api_image" {
  type        = string
  description = "Fully-qualified container image for the api service (Artifact Registry)."
}

variable "web_image" {
  type        = string
  description = "Fully-qualified container image for the web service (Artifact Registry)."
}

variable "min_instances" {
  type        = number
  description = "Minimum Cloud Run instances. prod=1, dev/staging=0."
}

variable "max_instances" {
  type        = number
  default     = 4
  description = "Maximum Cloud Run instances."
}

variable "web_public_api_url" {
  type        = string
  default     = ""
  description = "Public URL of the api service, threaded to web as NEXT_PUBLIC_API_URL."
}

variable "allow_unauthenticated" {
  type        = bool
  default     = true
  description = "Public (allUsers) invoker. Set false in orgs with Domain Restricted Sharing."
}
