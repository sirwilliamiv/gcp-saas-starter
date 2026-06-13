variable "project_id" {
  type        = string
  description = "GCP project id that owns the state bucket."
}

variable "bucket_name" {
  type        = string
  description = "Globally-unique name of the Terraform state bucket."
}

variable "location" {
  type        = string
  default     = "US"
  description = "Location of the state bucket."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Labels applied to the state bucket."
}
