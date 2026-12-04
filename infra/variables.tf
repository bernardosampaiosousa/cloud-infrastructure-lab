variable "project_id" {
  description = "Existing, dedicated sandbox GCP project."
  type        = string
}

variable "region" {
  type    = string
  default = "us-central1"
}

variable "deploy_service" {
  description = "Enable only after pushing an image and adding a secret version."
  type        = bool
  default     = false
}

variable "image" {
  description = "Immutable image reference in the lab's Artifact Registry."
  type        = string
  default     = ""
}

variable "secret_version" {
  description = "Numeric version of a secret populated outside Terraform."
  type        = string
  default     = "1"
  validation {
    condition     = can(regex("^[1-9][0-9]*$", var.secret_version))
    error_message = "Use a numeric secret version rather than latest."
  }
}
