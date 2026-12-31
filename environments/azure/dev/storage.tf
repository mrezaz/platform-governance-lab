resource "azurerm_storage_account" "workspace" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.workspace.name
  location                 = azurerm_resource_group.workspace.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  https_traffic_only_enabled      = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  tags = azurerm_resource_group.workspace.tags
}

resource "azurerm_storage_container" "workspace" {
  name                  = "workspace-data"
  storage_account_id    = azurerm_storage_account.workspace.id
  container_access_type = "private"
}