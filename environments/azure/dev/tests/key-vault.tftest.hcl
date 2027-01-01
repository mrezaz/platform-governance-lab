mock_provider "azurerm" {
  source = "./tests/mocks"
}

variables {
  storage_account_name = "stdevaulttest123"
  key_vault_name       = "kv-dev-test123"
  reader_object_id     = "22222222-2222-4222-8222-222222222222"
  owner                = " platform "
}

run "vault_controls_and_access" {
  command = apply

  assert {
    condition = (
      azurerm_key_vault.workspace.sku_name == "standard" &&
      azurerm_key_vault.workspace.rbac_authorization_enabled &&
      azurerm_key_vault.workspace.purge_protection_enabled &&
      azurerm_key_vault.workspace.soft_delete_retention_days == 7 &&
      azurerm_key_vault.workspace.tenant_id == data.azurerm_client_config.operator.tenant_id &&
      azurerm_key_vault.workspace.tags == tomap({ environment = "dev", owner = "platform", managed_by = "terraform" })
    )
    error_message = "Require the governed Standard vault with RBAC and protected seven-day retention."
  }

  assert {
    condition = (
      azurerm_role_assignment.operator.scope == azurerm_key_vault.workspace.id &&
      azurerm_role_assignment.operator.principal_id == data.azurerm_client_config.operator.object_id &&
      azurerm_role_assignment.operator.role_definition_name == "Key Vault Secrets Officer" &&
      azurerm_role_assignment.reader.scope == azurerm_key_vault.workspace.id &&
      azurerm_role_assignment.reader.principal_id == var.reader_object_id &&
      azurerm_role_assignment.reader.role_definition_name == "Key Vault Secrets User"
    )
    error_message = "Scope both grants to this vault and reserve secret management for the operator."
  }
}

run "reject_operator_as_reader" {
  command = plan
  variables {
    reader_object_id = "11111111-1111-4111-8111-111111111111"
  }
  expect_failures = [azurerm_key_vault.workspace]
}

run "reject_invalid_vault_name" {
  command = plan
  variables {
    key_vault_name = "kv--invalid"
  }
  expect_failures = [var.key_vault_name]
}

run "reject_invalid_reader_id" {
  command = plan
  variables {
    reader_object_id = "reader"
  }
  expect_failures = [var.reader_object_id]
}
