mock_provider "azurerm" {
  source = "./tests/mocks"
}

variables {
  probe_secret_name    = null
  storage_account_name = "stdevaulttest123"
  key_vault_name       = "kv-dev-test123"
  owner                = " platform "
}

run "vault_controls_and_access" {
  command = apply
  variables {
    enable_workspace_storage = false
  }

  assert {
    condition = (
      length(azurerm_storage_account.workspace) == 0 &&
      length(azurerm_storage_container.workspace) == 0 &&
      azurerm_user_assigned_identity.reader.tags == azurerm_resource_group.workspace.tags &&
      azurerm_user_assigned_identity.reader.location == azurerm_key_vault.workspace.location &&
      azurerm_user_assigned_identity.reader.resource_group_name == azurerm_key_vault.workspace.resource_group_name
    )
    error_message = "The identity-only lab should share the vault's group, location and tags without creating workspace storage."
  }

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
      azurerm_role_assignment.operator.principal_type == "User" &&
      azurerm_role_assignment.reader.principal_type == "ServicePrincipal" &&
      azurerm_role_assignment.reader.principal_id != azurerm_role_assignment.operator.principal_id &&
      azurerm_role_assignment.operator.principal_id == data.azurerm_client_config.operator.object_id &&
      azurerm_role_assignment.operator.role_definition_name == "Key Vault Secrets Officer" &&
      azurerm_role_assignment.reader.scope == azurerm_key_vault.workspace.id &&
      azurerm_role_assignment.reader.principal_id == azurerm_user_assigned_identity.reader.principal_id &&
      azurerm_role_assignment.reader.role_definition_name == "Key Vault Secrets User"
    )
    error_message = "Scope both grants to this vault and reserve secret management for the operator."
  }
}

run "reject_invalid_vault_name" {
  command = plan
  variables {
    key_vault_name = "kv--invalid"
  }
  expect_failures = [var.key_vault_name]
}
