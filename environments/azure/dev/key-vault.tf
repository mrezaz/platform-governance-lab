data "azurerm_client_config" "operator" {}

resource "azurerm_user_assigned_identity" "reader" {
  name                = "id-ai-dev-vault-reader"
  location            = azurerm_resource_group.workspace.location
  resource_group_name = azurerm_resource_group.workspace.name
  tags                = azurerm_resource_group.workspace.tags
}

resource "azurerm_key_vault" "workspace" {
  name                = var.key_vault_name
  location            = azurerm_resource_group.workspace.location
  resource_group_name = azurerm_resource_group.workspace.name
  tags                = azurerm_resource_group.workspace.tags
  tenant_id           = data.azurerm_client_config.operator.tenant_id
  sku_name            = "standard"

  rbac_authorization_enabled    = true
  public_network_access_enabled = true
  soft_delete_retention_days    = 7
  purge_protection_enabled      = true
}

resource "azurerm_role_assignment" "operator" {
  scope                = azurerm_key_vault.workspace.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.operator.object_id
  principal_type       = "User"
}

resource "azurerm_role_assignment" "reader" {
  scope                = azurerm_key_vault.workspace.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.reader.principal_id
  principal_type       = "ServicePrincipal"
}
