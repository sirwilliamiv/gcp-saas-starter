variable "project_id" {
  type        = string
  description = "GCP project id that hosts the uptime checks and alert policies."
}

variable "name_prefix" {
  type        = string
  description = "Prefix for check/policy display names (e.g. <app>-<env>)."
}

variable "alert_email" {
  type        = string
  description = "Email address that receives uptime alerts."
}

variable "checks" {
  type = map(object({
    host = string
    path = optional(string, "/")
  }))
  description = "Uptime checks keyed by short name (e.g. api, web). host is a bare hostname (no scheme)."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "user_labels applied to alert policies."
}
