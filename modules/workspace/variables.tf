variable "workspaces" {
  description = "Workspaces indexed by stable identifiers. The default key omits the key from the resource group name."
  type = map(object({
    environment = string
    owner       = string
    region      = optional(string, "australiaeast")
    custom_tags = optional(map(string), {})
  }))

  nullable = false

  validation {
    condition = alltrue([
      for key in keys(var.workspaces) : can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", key))
    ])
    error_message = "Workspace keys must use lowercase letters and digits separated by single hyphens."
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
