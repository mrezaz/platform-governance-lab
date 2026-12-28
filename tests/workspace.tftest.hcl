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

run "default_region" {
  command = plan

  assert {
    condition     = output.spec.region == "australiaeast"
    error_message = "Unexpected default region."
  }
}

run "secondary_region" {
  command = plan

  variables {
    region = "australiasoutheast"
  }

  assert {
    condition     = output.spec.region == "australiasoutheast"
    error_message = "The secondary Australian region was not applied."
  }
}

run "uppercase_region" {
  command = plan

  variables {
    region = "AUSTRALIAEAST"
  }

  assert {
    condition     = output.spec.region == "australiaeast"
    error_message = "Uppercase region input must be stored in lowercase."
  }
}

run "whitespace_region" {
  command = plan

  variables {
    region = "  AustraliaEast  "
  }

  assert {
    condition     = output.spec.region == "australiaeast"
    error_message = "Region must be stored in lowercase without surrounding whitespace."
  }
}

run "reject_unapproved_region" {
  command = plan

  variables {
    region = "eastus"
  }

  expect_failures = [var.region]
}

run "reject_empty_region" {
  command = plan

  variables {
    region = ""
  }

  expect_failures = [var.region]
}

run "default_tags" {
  command = plan

  assert {
    condition = output.spec.tags == {
      environment = "dev"
      owner       = "platform"
      managed_by  = "terraform"
    }
    error_message = "The default workspace must have exactly the three mandatory tags."
  }
}

run "custom_tag_values" {
  command = plan

  variables {
    custom_tags = {
      application = "AI Workspace"
      cost_center = "CC-100"
    }
  }

  assert {
    condition = output.spec.tags == {
      application = "AI Workspace"
      cost_center = "CC-100"
      environment = "dev"
      owner       = "platform"
      managed_by  = "terraform"
    }
    error_message = "The workspace must preserve custom values alongside mandatory tags."
  }
}

run "mandatory_tag_overrides" {
  command = plan

  variables {
    environment = "test"
    owner       = "security"
    custom_tags = {
      environment = "prod"
      owner       = "application-team"
      managed_by  = "manual"
    }
  }

  assert {
    condition = output.spec.tags == {
      environment = "test"
      owner       = "security"
      managed_by  = "terraform"
    }
    error_message = "Custom tags must not override any mandatory tag."
  }
}

run "mixed_case_tag_conflicts" {
  command = plan

  variables {
    custom_tags = {
      Environment = "prod"
      OWNER       = "application-team"
      Managed_By  = "manual"
    }
  }

  assert {
    condition = output.spec.tags == {
      environment = "dev"
      owner       = "platform"
      managed_by  = "terraform"
    }
    error_message = "Mandatory tag keys must take precedence over custom case variants."
  }
}

run "padded_owner_tag" {
  command = plan

  variables {
    owner = "  Security Team  "
  }

  assert {
    condition     = output.spec.tags.owner == "Security Team"
    error_message = "The owner tag must omit surrounding whitespace and preserve the owner's casing."
  }
}

run "reject_duplicate_custom_tag_keys" {
  command = plan

  variables {
    custom_tags = {
      application = "ai-workspace"
      Application = "different-workspace"
    }
  }

  expect_failures = [var.custom_tags]
}

run "reject_empty_custom_tag_key" {
  command = plan

  variables {
    custom_tags = {
      "" = "ai-workspace"
    }
  }

  expect_failures = [var.custom_tags]
}

run "reject_whitespace_padded_custom_tag_key" {
  command = plan

  variables {
    custom_tags = {
      " Owner " = "application-team"
    }
  }

  expect_failures = [var.custom_tags]
}
