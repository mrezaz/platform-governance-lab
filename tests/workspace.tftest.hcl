run "development_defaults" {
  command = plan
  assert {
    condition     = output.spec.name == "rg-ai-dev"
    error_message = "Unexpected default resource group name."
  }
}

run "default_owner" {
  command = plan

  assert {
    condition     = output.spec.tags.owner == "platform"
    error_message = "Default owner was not applied."
  }
}

run "test_environment" {
  command = plan
  variables {
    environment = "test"
  }
  assert {
    condition     = output.spec.name == "rg-ai-test" && output.spec.tags.environment == "test"
    error_message = "Name and environment tag must agree."
  }
}

run "reject_production" {
  command = plan
  variables {
    environment = "prod"
  }
  expect_failures = [var.environment]
}

run "custom_owner" {
  command = plan

  variables {
    owner = "security"
  }

  assert {
    condition     = output.spec.tags.owner == "security"
    error_message = "Custom ownership was not applied."
  }
}

run "reject_empty_owner" {
  command = plan

  variables {
    owner = ""
  }

  expect_failures = [var.owner]
}

run "reject_whitespace_owner" {
  command = plan

  variables {
    owner = "   "
  }

  expect_failures = [var.owner]
}
