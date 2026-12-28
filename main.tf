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

resource "terraform_data" "workspace" {
  input = {
    name   = "rg-ai-${var.environment}"
    region = "australiaeast"
    tags = {
      owner       = var.owner
      environment = var.environment
    }
  }
}

output "spec" {
  value = terraform_data.workspace.input
}
