run "development_defaults" {
  command = plan
  assert {
    condition     = output.spec.name == "rg-ai-dev"
    error_message = "Unexpected default resource group name."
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
