run "apply_default_workspace" {
  command = apply

  assert {
    condition     = length(output.workspace_specs) == 1 && output.workspace_specs["default"] == output.spec
    error_message = "The keyed output must expose the same default workspace as the legacy output."
  }
}

run "add_workspace_without_replacing_default" {
  command = plan

  variables {
    workspaces = {
      analytics = {
        environment = "test"
        owner       = "  Data Team  "
        region      = "  AustraliaSouthEast  "
        custom_tags = {
          application = "reporting"
          OWNER       = "override"
        }
      }
    }
  }

  assert {
    condition = (
      module.workspace.workspace_ids["default"] != "" &&
      output.workspace_specs["default"] == run.apply_default_workspace.spec
    )
    error_message = "Adding a workspace must leave the existing workspace's resource ID known and its specification unchanged."
  }

  assert {
    condition = output.workspace_specs["analytics"] == {
      name   = "rg-ai-analytics-test"
      region = "australiasoutheast"
      tags = {
        application = "reporting"
        environment = "test"
        managed_by  = "terraform"
        owner       = "Data Team"
      }
    }
    error_message = "The additional workspace must expose its own normalized specification and governed tags."
  }
}

run "reject_invalid_workspace_key" {
  command = plan

  variables {
    workspaces = {
      " Bad Key " = { environment = "dev", owner = "platform" }
    }
  }

  expect_failures = [var.workspaces]
}

run "reject_reserved_workspace_key" {
  command = plan

  variables {
    workspaces = {
      default = { environment = "dev", owner = "platform" }
    }
  }

  expect_failures = [var.workspaces]
}

run "reject_invalid_workspace_environment" {
  command = plan

  variables {
    workspaces = {
      analytics = { environment = "prod", owner = "platform" }
    }
  }

  expect_failures = [var.workspaces]
}

run "reject_invalid_workspace_owner" {
  command = plan

  variables {
    workspaces = {
      analytics = { environment = "dev", owner = "  " }
    }
  }

  expect_failures = [var.workspaces]
}

run "reject_invalid_workspace_region" {
  command = plan

  variables {
    workspaces = {
      analytics = { environment = "dev", owner = "platform", region = "eastus" }
    }
  }

  expect_failures = [var.workspaces]
}

run "reject_invalid_workspace_tag_keys" {
  command = plan

  variables {
    workspaces = {
      analytics = {
        environment = "dev"
        owner       = "platform"
        custom_tags = { " Owner " = "other" }
      }
    }
  }

  expect_failures = [var.workspaces]
}
