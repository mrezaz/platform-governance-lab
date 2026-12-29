output "workspace_specs" {
  description = "Workspace specifications indexed by their stable workspace keys."
  value       = { for key, workspace in terraform_data.workspace : key => workspace.input }
}

output "workspace_ids" {
  description = "Resource IDs indexed by workspace key."
  value       = tomap({ for key, workspace in terraform_data.workspace : key => workspace.id })
}
