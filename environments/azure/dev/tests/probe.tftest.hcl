mock_provider "azurerm" {
  source = "./tests/mocks"
}

variables {
  storage_account_name     = "stdevaulttest123"
  key_vault_name           = "kv-dev-test123"
  enable_workspace_storage = false
  probe_secret_name        = null
}

run "disabled_before_seeding" {
  command = plan
  assert {
    condition     = length(azurerm_container_group.probe) == 0
    error_message = "No probe should run before seeding."
  }
}

run "managed_identity_only" {
  command = apply
  variables {
    probe_secret_name = "probe-0123456789abcdef01234567"
  }
  assert {
    condition = (
      azurerm_container_group.probe[0].identity[0].type == "UserAssigned" &&
      one(azurerm_container_group.probe[0].identity[0].identity_ids) == azurerm_user_assigned_identity.reader.id &&
      azurerm_container_group.probe[0].container[0].environment_variables == tomap({
        CLIENT_ID   = azurerm_user_assigned_identity.reader.client_id
        VAULT_NAME  = azurerm_key_vault.workspace.name
        SECRET_NAME = var.probe_secret_name
      }) &&
      length(azurerm_container_group.probe[0].image_registry_credential) == 0
    )
    error_message = "Use only the vault reader identity and non-secret metadata."
  }
  assert {
    condition = (
      azurerm_container_group.probe[0].os_type == "Linux" &&
      azurerm_container_group.probe[0].restart_policy == "Never" &&
      azurerm_container_group.probe[0].ip_address_type == "None" &&
      length(azurerm_container_group.probe[0].container[0].ports) == 0 &&
      strcontains(azurerm_container_group.probe[0].container[0].commands[4], "signal.alarm(120)")
    )
    error_message = "Run a time-limited Linux probe without ingress or restarts."
  }
}

run "reject_non_probe_name" {
  command = plan
  variables {
    probe_secret_name = "production"
  }
  expect_failures = [var.probe_secret_name]
}
