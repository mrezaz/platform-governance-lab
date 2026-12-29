terraform {
  required_version = ">= 1.6.0, < 2.0.0"
}

locals {
  mandatory_tags = {
    for key, workspace in var.workspaces : key => {
      environment = workspace.environment
      owner       = trimspace(workspace.owner)
      managed_by  = "terraform"
    }
  }
}

resource "terraform_data" "workspace" {
  for_each = var.workspaces

  input = {
    name   = each.key == "default" ? "rg-ai-${each.value.environment}" : "rg-ai-${each.key}-${each.value.environment}"
    region = lower(trimspace(each.value.region))
    tags = merge({
      for key, value in each.value.custom_tags : key => value
      if !contains(keys(local.mandatory_tags[each.key]), lower(key))
    }, local.mandatory_tags[each.key])
  }
}
