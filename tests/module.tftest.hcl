run "independent_callers" {
  command = plan
  module {
    source = "./tests/fixtures/two_callers"
  }

  assert {
    condition = module.core.workspace_specs.default == {
      name   = "rg-ai-dev"
      region = "australiaeast"
      tags   = { environment = "dev", owner = "platform", managed_by = "terraform" }
    }
    error_message = "The first caller must retain its own defaults and tags."
  }

  assert {
    condition = module.reporting.workspace_specs.default == {
      name   = "rg-ai-test"
      region = "australiasoutheast"
      tags   = { environment = "test", owner = "Data", managed_by = "terraform", application = "reports" }
    }
    error_message = "The second caller must normalize its inputs and protect mandatory tags."
  }
}

run "reject_duplicate_tags_in_direct_call" {
  command = plan
  module {
    source = "./modules/workspace"
  }
  variables {
    workspaces = {
      analytics = {
        environment = "dev"
        owner       = "data"
        custom_tags = { app = "one", App = "two" }
      }
    }
  }
  expect_failures = [var.workspaces]
}
