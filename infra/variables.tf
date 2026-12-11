variable "project_id" {
  description = "Existing, dedicated sandbox GCP project."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id))
    error_message = "Use a standard GCP project ID (6-30 lowercase letters, digits and hyphens)."
  }
}

variable "region" {
  type    = string
  default = "us-central1"
  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+$", var.region))
    error_message = "Use a GCP region name such as us-central1."
  }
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


variable "stable_revision" {
  description = "Previously validated revision of cloud-lab. Empty on first deployment."
  type        = string
  default     = ""
  validation {
    condition     = var.stable_revision == "" || can(regex("^cloud-lab-[a-z0-9]([a-z0-9-]*[a-z0-9])?$", var.stable_revision))
    error_message = "Use an existing cloud-lab revision name."
  }
}

variable "candidate_revision" {
  description = "Explicit, immutable revision name for a new rollout."
  type        = string
  default     = ""
  validation {
    condition     = var.candidate_revision == "" || can(regex("^cloud-lab-[a-z0-9]([a-z0-9-]*[a-z0-9])?$", var.candidate_revision))
    error_message = "Use a cloud-lab revision name."
  }
}

variable "candidate_percent" {
  description = "Traffic to the candidate during a controlled rollout; default zero."
  type        = number
  default     = 0
  validation {
    condition     = var.candidate_percent >= 0 && var.candidate_percent <= 100 && floor(var.candidate_percent) == var.candidate_percent
    error_message = "Traffic must be an integer from 0 to 100."
  }
}
