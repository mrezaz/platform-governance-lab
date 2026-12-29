module "core" {
  source = "../../../modules/workspace"
  workspaces = {
    default = { environment = "dev", owner = "platform" }
  }
}

module "reporting" {
  source = "../../../modules/workspace"
  workspaces = {
    default = {
      environment = "test"
      owner       = " Data "
      region      = " AustraliaSouthEast "
      custom_tags = { OWNER = "override", application = "reports" }
    }
  }
}
