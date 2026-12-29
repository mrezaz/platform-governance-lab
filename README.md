# Platform governance lab

Can a team provision an AI workspace and explain why a specific request was allowed or blocked?

**Stage 0 • Local Terraform prototype.** This models an Azure resource group using the built-in terraform_data resource. It stores a specification locally. There is no Azure deployment, identity check or AI service yet.

The [Azure development sandbox](environments/azure/dev/README.md) is a separate Terraform root with independent state. Commands run from the repository root continue to manage only the local prototype.

## Run in PowerShell with Terraform 1.6+ (1.x)

```powershell
terraform init
terraform fmt -check -recursive
terraform validate
terraform test
terraform plan
terraform apply
terraform output spec
terraform plan
terraform plan -var="environment=test"
terraform plan -var="environment=prod"
terraform destroy
```

Review each prompt. Expect the tests to pass, a clean second plan, a proposed change for test and a validation error for prod. The last command removes the local resource. Use synthetic examples throughout. Keep state, saved plans and credentials out of Git.

## Workspace tags

Set `custom_tags` in a `.tfvars` file to add workspace metadata. The default is an empty map.

```hcl
owner = "  platform  "
custom_tags = {
  application = "ai-workspace"
  cost_center = "CC-100"
  Owner       = "application-team"
}
```

The workspace preserves `application` and `cost_center`. With the default environment, it also sets `environment = "dev"`, `owner = "platform"` (trimmed), and `managed_by = "terraform"`. Mandatory keys take precedence regardless of case, so `Owner` is discarded. Custom keys and values otherwise keep their original spelling. Terraform rejects custom maps with case-insensitive duplicate keys, such as `Application` and `application` in the same map.

Custom tag keys must be non-empty and have no leading or trailing whitespace.

Resource tags are configurable metadata. They carry no verified caller identity, so authentication must rely on a verified identity from the access system.

## Multiple lab workspaces

The top-level inputs still configure the workspace keyed as `default`. Add independent workspaces through the `workspaces` map in a variable file such as `lab.tfvars`:

```hcl
workspaces = {
  analytics = {
    environment = "test"
    owner       = "data-team"
    region      = "australiasoutheast"
    custom_tags = { application = "reporting" }
  }
}
```

Each entry requires an environment and an owner. Region defaults to `australiaeast`, and custom tags default to an empty map. The same region and tag rules apply to each workspace. Use stable lowercase keys such as `analytics` or `risk-lab`. Terraform uses the key in the resource address, so renaming it changes the instance identity. After applying, `terraform output workspace_specs` shows the specifications by key. `terraform output spec` still shows the default workspace.

### Existing state

The root calls [the workspace module](modules/workspace/README.md). Two chained `moved` blocks support both previous layouts. The original `terraform_data.workspace` first becomes `terraform_data.workspace["default"]`. Every keyed instance then moves to `module.workspace.terraform_data.workspace["<key>"]` with its key and ID intact.

Run `terraform init`, then `terraform plan -out=migration.tfplan` with the same variable files and overrides as before. Expect **0 to add, 0 to change, 0 to destroy**. Older states may gain the `workspace_specs` output. If Terraform proposes a replacement, stop and check the inputs and keys. Run `terraform apply migration.tfplan` only after reviewing the moves, then repeat the plan with the same inputs to confirm a clean result. No manual state moves are needed.

With only the default workspace applied and its inputs unchanged, run `terraform plan -var-file=lab.tfvars` using the example above. Expect one addition for `module.workspace.terraform_data.workspace["analytics"]` and zero changes or destructions to existing workspaces.

## First contribution

Create a branch called feature/owner. Write a test for a custom owner, observe the failure, then replace the hardcoded owner with a variable. Reject whitespace-only values and test that case. Explain in the PR why a tag alone cannot prove who requested access.

## Planned demonstrations

1. Use the isolated Azure sandbox to create a resource group, detect a manual tag change, repair it and remove the group.
2. Check sanitised Terraform plan fixtures with OPA. Show one rejected change and its correction in CI.
3. Put a mock model behind a gateway. Verify denied calls never reach the model. Record decisions without prompt content.
4. Stop OPA during a demo. Measure failed requests, restore service and publish a recovery runbook.

For every demo include the reproduction command, expected and observed results, one design trade-off and one limitation. Mark work complete only after reproducing it from a clean checkout.
