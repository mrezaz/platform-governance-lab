mock_resource "azurerm_user_assigned_identity" {
  defaults = {
    id           = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/rg-ai-dev/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ai-dev-vault-reader"
    principal_id = "22222222-2222-4222-8222-222222222222"
    client_id    = "33333333-3333-4333-8333-333333333333"
  }
}

mock_data "azurerm_client_config" {
  defaults = {
    tenant_id = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    object_id = "11111111-1111-4111-8111-111111111111"
  }
}

mock_resource "azurerm_key_vault" {
  defaults = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/rg-ai-dev/providers/Microsoft.KeyVault/vaults/kv-dev-test123"
  }
}

mock_resource "azurerm_storage_account" {
  defaults = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000000/resourceGroups/rg-ai-dev/providers/Microsoft.Storage/storageAccounts/stdevaulttest123"
  }
}
