# Managed identity and Key Vault

## Stage 1 — Identity and permissions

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

## Stage 2 — Deploy the disposable probe

Use Python 3 and the original operator session. Check that Microsoft.ContainerInstance is registered, review [Australia East ACI pricing](https://azure.microsoft.com/pricing/details/container-instances/) and confirm budget alerts. Keep tracing, debug logging and traffic capture off. CI uses mock providers only.

```powershell
az provider show --namespace Microsoft.ContainerInstance --query registrationState
python -B vault_lab.py seed
terraform plan -out=kan19-stage2.tfplan
```

The operator generates a random value in memory, writes it directly to the vault with a two-hour expiry and saves only a random name in ignored `kan19-probe.auto.tfvars.json`. Keep this file until teardown. Expect exactly one additional resource. Review the plan before applying.

```powershell
terraform apply kan19-stage2.tfplan
```

The Linux group runs once with one vCPU, 1 GB memory, no IP address, no inbound ports and restart policy Never. A 120-second alarm limits the process after startup. Image provisioning takes additional time. The script selects the attached user-assigned identity by client ID at the [ACI managed identity endpoint](https://learn.microsoft.com/azure/container-instances/container-instances-managed-identity). It uses the same in-memory token for both requests. No app registration, password or registry credential is required.

## Stage 3 — Verify access and convergence

```powershell
python -B vault_lab.py verify
terraform plan -detailed-exitcode
```

Wait for termination with exit 0. Verification requires exactly two success lines, a nonempty read (200) and a write rejected with 403 ForbiddenByRbac. A network failure or an unrelated 403 fails the test. The verifier checks the live identity and networking, compares the seeded value against captured logs and current state in memory, scans state for JWTs and checks the container's environment and credential settings. It suppresses unrecognized output. These checks cover the current Terraform state and ACI logs only. Do not publish raw plans, state, tokens or logs.

Require a Terraform exit code of 0. A terminated one-shot container is expected. Run verification before the secret expires and before deleting it.

## Cleanup

Inspect the dev inventory and review the full destroy plan before deleting anything. For this storage-disabled exercise expect six deletions including the probe, both role assignments, identity, vault and dev group. Stop for any unexpected items.

```powershell
az resource list -g rg-ai-dev --query "[].type"
terraform plan -destroy -out=kan19-destroy.tfplan
python -B vault_lab.py delete
terraform apply kan19-destroy.tfplan
terraform state list
az group exists -n rg-ai-dev
```

Once verified, retire the ignored KAN-19 settings and saved plans. Preserve the separate backend settings and storage account.

After the final stage, follow the [dev teardown procedure](README.md#recovery-and-cleanup). Check that the dev group and identity are gone, state is empty and the backend blob remains accessible. Verify the scheduled purge with `az keyvault show-deleted --name $vault --query properties.scheduledPurgeDate`. Seven-day purge protection reserves the name after deletion. Terraform neither purges nor automatically recovers deleted vaults.
