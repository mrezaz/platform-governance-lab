run "workspace_tag_isolation" {
  command = plan

  variables {
    custom_tags = { application = "core" }
    workspaces = {
      analytics = {
        environment = "test"
        owner       = "data"
        custom_tags = { application = "reporting" }
      }
    }
  }

  assert {
    condition = (
      output.workspace_specs["default"].tags.application == "core" &&
      output.workspace_specs["analytics"].tags.application == "reporting"
    )
    error_message = "Each workspace must retain its own application tag."
  }
}
