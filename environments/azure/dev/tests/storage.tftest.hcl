mock_provider "azurerm" {
  source = "./tests/mocks"
}

variables {
  key_vault_name       = "kv-dev-storage-test"
  reader_object_id     = "22222222-2222-4222-8222-222222222222"
  storage_account_name = "stpgdevtest123"
}

run "enforce_https" {
  command = plan

  assert {
    condition     = azurerm_storage_account.workspace.https_traffic_only_enabled
    error_message = "Storage must require HTTPS."
  }
}

run "enforce_minimum_tls" {
  command = plan

  assert {
    condition     = azurerm_storage_account.workspace.min_tls_version == "TLS1_2"
    error_message = "Storage must require TLS 1.2."
  }
}

run "prevent_anonymous_access" {
  command = plan

  assert {
    condition     = !azurerm_storage_account.workspace.allow_nested_items_to_be_public
    error_message = "Anonymous blob access must be disabled."
  }
}

run "enforce_private_container" {
  command = plan

  assert {
    condition     = azurerm_storage_container.workspace.container_access_type == "private"
    error_message = "The container must be private."
  }
}

run "enforce_governance_tags" {
  command = plan

  variables {
    owner = " security "
  }

  assert {
    condition = (
      azurerm_storage_account.workspace.tags["environment"] == "dev" &&
      azurerm_storage_account.workspace.tags["managed_by"] == "terraform" &&
      azurerm_storage_account.workspace.tags["owner"] == "security"
    )
    error_message = "Storage must preserve the environment, management and trimmed owner tags."
  }
}

run "reject_invalid_storage_name" {
  command = plan

  variables {
    storage_account_name = "INVALID-NAME"
  }

  expect_failures = [var.storage_account_name]
}
