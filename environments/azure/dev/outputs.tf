output "spec" {
  description = "Development workspace metadata."
  value = {
    name   = azurerm_resource_group.workspace.name
    region = azurerm_resource_group.workspace.location
    tags   = azurerm_resource_group.workspace.tags
  }
}
