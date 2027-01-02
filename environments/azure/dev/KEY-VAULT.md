# Stage 1 — Identity and permissions

Run from `environments/azure/dev` in PowerShell with the [remote backend](README.md) configured. Stage 1 ends with a vault, a managed identity and two role assignments in the dev group. Leave them in place for the workload exercise. No secret or container group is needed yet.

## Access model

The [user-assigned managed identity](https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/overview) exists independently of any compute instance. Replacing a workload leaves its identity and grants intact. Azure deletes a system-assigned identity with its parent resource. Restrict who can attach the reader identity to compute because that workload inherits its access.

Terraform grants **Key Vault Secrets User** to the identity's principal ID and **Key Vault Secrets Officer** to the signed-in operator. Both assignments are scoped to this vault. The reader can read all secrets in the vault. Only the operator receives secret-management rights from this configuration. Check inherited permissions separately. [Managing a vault and accessing secrets](https://learn.microsoft.com/azure/key-vault/general/rbac-guide) use separate permissions. Use the same operator for subsequent applies to avoid reassigning the officer role.

The Standard vault uses a public HTTPS endpoint with Entra authentication and RBAC. There is no private endpoint or IP allowlist. Use disposable lab data only. The previous application password probe is retired. Do not supply `reader_object_id` or create an app registration.

## Prepare and deploy

Verify the personal subscription, current budget, alerts and [Key Vault rates](https://azure.microsoft.com/pricing/details/key-vault/). Confirm Microsoft.ManagedIdentity and Microsoft.KeyVault are registered. Inspect inventory and state before selecting the storage option.

```powershell
az account show --query "{name:name,state:state}"
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
az provider list --query "[?namespace=='Microsoft.ManagedIdentity' || namespace=='Microsoft.KeyVault'].{provider:namespace,state:registrationState}" -o table
az resource list --query "[].{group:resourceGroup,type:type}"
terraform state list
```

For a fresh dev environment only, generate a unique vault name once. Keep the ignored settings file across stages. Setting `enable_workspace_storage = false` on a deployment with existing workspace storage would schedule its deletion. Leave the default enabled in that case. The independent state account is outside this root.

```powershell
if (Test-Path kan19.auto.tfvars.json) { throw 'Reuse the existing settings instead of regenerating the name' }
@{
  key_vault_name = 'kv-ai-dev-' + [guid]::NewGuid().ToString('N').Substring(0,12)
  enable_workspace_storage = $false
} | ConvertTo-Json | Set-Content kan19.auto.tfvars.json -Encoding ascii
terraform plan -out=kan19-stage1.tfplan
```

From empty state expect five additions, covering the group, identity, vault and both grants. Stop if any other changes appear. Apply only after reviewing the saved plan.

```powershell
terraform apply kan19-stage1.tfplan
$vault = (Get-Content -Raw kan19.auto.tfvars.json | ConvertFrom-Json).key_vault_name
$scope = az keyvault show -g rg-ai-dev -n $vault --query id -o tsv
$reader = az identity show -g rg-ai-dev -n id-ai-dev-vault-reader --query principalId -o tsv
$operator = az ad signed-in-user show --query id -o tsv
if (!$scope -or !$reader -or !$operator) { throw 'Check the deployed vault and principals' }
az role assignment list --scope $scope --assignee $reader --include-inherited --query "[].roleDefinitionName"
az role assignment list --scope $scope --assignee $operator --query "[].roleDefinitionName"
terraform plan -detailed-exitcode
```

Expect the reader and officer roles respectively and exit 0. Allow time for role propagation. These checks verify configuration. Testing a real read and denied write requires the workload in a later stage.

## Cleanup

After the final stage, follow the [dev teardown procedure](README.md#recovery-and-cleanup). Check that the dev group and identity are gone, state is empty and the backend blob remains accessible. Verify the scheduled purge with `az keyvault show-deleted --name $vault --query properties.scheduledPurgeDate`. Seven-day purge protection reserves the name after deletion. Terraform neither purges nor automatically recovers deleted vaults.
