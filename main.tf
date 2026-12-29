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

variable "workspaces" {
  description = "Additional workspaces keyed by stable lowercase identifiers. The default key is reserved for the workspace configured by the top-level inputs."
  type = map(object({
    environment = string
    owner       = string
    region      = optional(string, "australiaeast")
    custom_tags = optional(map(string), {})
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for key in keys(var.workspaces) : key != "default" && can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", key))
    ])
    error_message = "Workspace keys must use lowercase letters and digits separated by single hyphens, and cannot be default."
  }

  validation {
    condition = alltrue([
      for workspace in values(var.workspaces) : try(
        contains(["dev", "test"], workspace.environment) && trimspace(workspace.owner) != "", false
      )
    ])
    error_message = "Each workspace must specify dev or test as its environment and a non-blank owner."
  }

  validation {
    condition = alltrue([
      for workspace in values(var.workspaces) : try(
        contains(["australiaeast", "australiasoutheast"], lower(trimspace(workspace.region))), false
      )
    ])
    error_message = "Each workspace region must be australiaeast or australiasoutheast."
  }

  validation {
    condition = alltrue([
      for workspace in values(var.workspaces) : try(
        length(distinct([for key in keys(workspace.custom_tags) : lower(key)])) == length(workspace.custom_tags) &&
        alltrue([for key in keys(workspace.custom_tags) : key != "" && key == trimspace(key)]), false
      )
    ])
    error_message = "Each workspace's custom tag keys must be non-empty, have no surrounding whitespace, and be unique regardless of casing."
  }
}

locals {
  workspaces = merge(var.workspaces, {
    default = {
      environment = var.environment
      owner       = var.owner
      region      = var.region
      custom_tags = var.custom_tags
    }
  })

  mandatory_tags = {
    for key, workspace in local.workspaces : key => {
      environment = workspace.environment
      owner       = trimspace(workspace.owner)
      managed_by  = "terraform"
    }
  }
}

moved {
  from = terraform_data.workspace
  to   = terraform_data.workspace["default"]
}

resource "terraform_data" "workspace" {
  for_each = local.workspaces

  input = {
    name   = each.key == "default" ? "rg-ai-${each.value.environment}" : "rg-ai-${each.key}-${each.value.environment}"
    region = lower(trimspace(each.value.region))
    tags = merge({
      for key, value in each.value.custom_tags : key => value
      if !contains(keys(local.mandatory_tags[each.key]), lower(key))
    }, local.mandatory_tags[each.key])
  }
}

output "spec" {
  description = "Specification for the default workspace."
  value       = terraform_data.workspace["default"].input
}

output "workspace_specs" {
  description = "Workspace specifications indexed by their stable workspace keys."
  value       = { for key, workspace in terraform_data.workspace : key => workspace.input }
}
