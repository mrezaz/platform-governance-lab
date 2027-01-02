variable "key_vault_name" {
  description = "Globally unique development vault name. Choose a fresh name after teardown."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]{1,22}[a-zA-Z0-9]$", var.key_vault_name)) && !strcontains(var.key_vault_name, "--")
    error_message = "Use 3-24 letters, digits or single hyphens. Start with a letter and end with a letter or digit."
  }
}

variable "enable_workspace_storage" {
  description = "Create the workspace data account and container. Disable only for an isolated lab with no existing workspace data."
  type        = bool
  default     = true
  nullable    = false
}

variable "owner" {
  description = "Team responsible for the development sandbox."
  type        = string
  default     = "platform"
  nullable    = false

  validation {
    condition     = trimspace(var.owner) != ""
    error_message = "Owner must not be blank."
  }
}

variable "region" {
  description = "Australian location for the resource group metadata."
  type        = string
  default     = "australiaeast"
  nullable    = false

  validation {
    condition     = contains(["australiaeast", "australiasoutheast"], lower(trimspace(var.region)))
    error_message = "Choose australiaeast or australiasoutheast."
  }
}

variable "storage_account_name" {
  description = "Globally unique Azure storage account name."
  type        = string
  nullable    = false

  validation {
    condition = can(
      regex("^[a-z0-9]{3,24}$", var.storage_account_name)
    )
    error_message = "Must contain 3-24 lowercase letters or numbers."
  }
}
