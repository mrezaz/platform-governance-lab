resource "azurerm_resource_group" "workspace" {
  name     = "rg-ai-dev"
  location = lower(trimspace(var.region))

  tags = {
    environment = "dev"
    owner       = trimspace(var.owner)
    managed_by  = "terraform"
  }
}
