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