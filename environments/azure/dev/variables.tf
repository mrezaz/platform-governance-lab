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
