# Workspace module

Each map entry creates one local `terraform_data` resource. This module models a resource group without deploying to Azure.

```hcl
module "labs" {
  source = "./modules/workspace"
  workspaces = {
    analytics = { environment = "test", owner = "data" }
  }
}
```

The required `workspaces` map accepts lowercase alphanumeric keys with single hyphen separators. Names follow `rg-ai-<key>-<environment>`. The optional key `default` produces `rg-ai-<environment>`.

| Field | Type | Rules |
| --- | --- | --- |
| environment | string | Required, either `dev` or `test` |
| owner | string | Required, trimmed and nonblank |
| region | string | Defaults to `australiaeast`. Also accepts `australiasoutheast`. Trimmed and lowercased. |
| custom_tags | map(string) | Defaults to `{}`. Keys must be nonempty, unpadded and unique ignoring case. |

Terraform infers output types from the expressions. Each entry in `workspace_specs` has string fields `name` and `region` plus a `tags` object with caller-specific keys. Mandatory tags `environment`, `owner` and `managed_by = "terraform"` override custom tags regardless of case. Read a name with `module.labs.workspace_specs["analytics"].name`. The `workspace_ids` output is a `map(string)` indexed by the same keys.

The root retains input validation for existing callers. The module also validates direct calls. Keep both sets of rules aligned when changing policy. See the [two-caller fixture](../../tests/fixtures/two_callers/main.tf) and [migration instructions](../../README.md#existing-state).
