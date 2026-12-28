terraform {
  required_version = ">= 1.6.0, < 2.0.0"
}

variable "environment" {
  type    = string
  default = "dev"

  validation {
    condition     = contains(["dev", "test"], var.environment)
    error_message = "Choose dev or test for this sandbox."
  }
}

variable "owner" {
  type    = string
  default = "platform"

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "Owner must not be empty or whitespace-only."
  }
}

variable "region" {
  description = "Approved Australian region in which infrastructure is deployed. Input is case-insensitive and surrounding whitespace is removed."
  type        = string
  default     = "australiaeast"

  validation {
    condition = contains(
      ["australiaeast", "australiasoutheast"],
      lower(trimspace(var.region))
    )
    error_message = "Region must be either australiaeast or australiasoutheast (case-insensitive; surrounding whitespace is ignored)."
  }
}

variable "custom_tags" {
  description = "Additional workspace tags. Mandatory tags take precedence regardless of key casing."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition     = length(distinct([for key in keys(var.custom_tags) : lower(key)])) == length(var.custom_tags)
    error_message = "Custom tag keys must be unique regardless of casing."
  }

  validation {
    condition = alltrue([
      for key in keys(var.custom_tags) : key != "" && key == trimspace(key)
    ])
    error_message = "Custom tag keys must be non-empty and cannot have leading or trailing whitespace."
  }
}

locals {
  mandatory_tags = {
    environment = var.environment
    owner       = trimspace(var.owner)
    managed_by  = "terraform"
  }

  custom_tags = {
    for key, value in var.custom_tags : key => value
    if !contains(keys(local.mandatory_tags), lower(key))
  }
}

resource "terraform_data" "workspace" {
  input = {
    name   = "rg-ai-${var.environment}"
    region = lower(trimspace(var.region))
    tags   = merge(local.custom_tags, local.mandatory_tags)
  }
}

output "spec" {
  value = terraform_data.workspace.input
}
