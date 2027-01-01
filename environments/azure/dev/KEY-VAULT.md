# Manual Key Vault lab

Run from the Azure dev root with PowerShell, Azure CLI, Python 3 and the [configured remote backend](README.md). The subscription must support role assignments and have Microsoft.KeyVault registered. Use a personal tenant where you can create and remove a disposable application. Review [Key Vault operations](https://azure.microsoft.com/pricing/details/key-vault/) and storage charges against your budget. Never use production data.

## Access model

Vault management and secret access use [separate authorization planes](https://learn.microsoft.com/azure/key-vault/general/rbac-guide). Key Vault Contributor can manage vault settings without reading secret values. Subscription owners can assign roles. Inspect inherited grants too. Terraform grants the signed-in user Key Vault Secrets Officer to manage secrets and a separate service principal Key Vault Secrets User to read them. Both grants cover every secret in this vault only. Use the same user for deployment and teardown.

The public HTTPS endpoint permits access from the lab workstation without a private network. Entra authentication and RBAC restrict data access. There is no IP allowlist or private endpoint. Use an isolated vault for the probe.

## Prepare a fresh identity

Check the selected subscription and dev inventory first. Stop on errors. Keep the application ID privately for cleanup. Use a fresh suffix each run. Never point the probe at a shared application.

```powershell
az account show --query "{name:name,state:state}"
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
az provider show --namespace Microsoft.KeyVault --query registrationState
az resource list --query "[].{group:resourceGroup,type:type}"
terraform state list
if (Test-Path kan18.auto.tfvars.json) { throw 'Inspect existing lab inputs before continuing' }
$suffix = [guid]::NewGuid().ToString('N').Substring(0,12)
$app = az ad app create --display-name "kan18-reader-$suffix" --sign-in-audience AzureADMyOrg -o json | ConvertFrom-Json
if (!$app.appId) { throw 'Application creation failed' }
$sp = az ad sp create --id $app.appId -o json | ConvertFrom-Json
if (!$sp.id) { throw 'Inspect the disposable application before retrying' }
$vault = "kv-ai-dev-$suffix"
@{key_vault_name=$vault; reader_object_id=$sp.id} | ConvertTo-Json | Set-Content kan18.auto.tfvars.json -Encoding ascii
terraform plan -out=kan18-create.tfplan
```

Review the full plan. From empty state expect six creates including the workspace storage account and container. Stop for unexpected actions or any backend resources. Apply the saved plan only after review.

```powershell
terraform apply kan18-create.tfplan
$scope = az keyvault show -n $vault --query id -o tsv
az role assignment list --scope $scope --include-inherited --query "[].roleDefinitionName"
python verify_vault.py
terraform plan -detailed-exitcode
```

Allow time for RBAC propagation. Run the probe manually without tracing, debug logging or traffic capture. It creates a ten-minute app password through Microsoft Graph in memory and removes it immediately after obtaining a reader token. The token remains valid until expiry. The operator writes a randomly named, 15-minute test secret over HTTPS. Require a matching reader GET (200) and reader PUT (403 ForbiddenByRbac). The operator then soft-deletes the probe. A failed authentication or network request cannot prove read-only access. Confirm the follow-up plan exits 0.

## Cleanup

Check that the dev group contains only lab resources and no needed data. Review `terraform plan -destroy -out=kan18-destroy.tfplan` for exactly the six lab deletions. Apply with `terraform apply kan18-destroy.tfplan`. Confirm `az group exists -n rg-ai-dev` returns false, `terraform state list` is empty, and the [backend blob](README.md#select-the-correct-state) still exists.

Verify the disposable app and principal match the saved suffix and IDs before running `az ad app delete --id $app.appId`. Check both objects are gone. If interrupted, inspect the application for a remaining probe credential and remove the temporary app. Retire the ignored lab inputs and plans once cleanup succeeds.

Check `az keyvault show-deleted --name $vault --query properties.scheduledPurgeDate`. [Soft delete and purge protection](https://learn.microsoft.com/azure/key-vault/general/soft-delete-overview) reserve the name for seven days. Terraform neither purges on destroy nor automatically recovers deleted vaults. Recovery requires reassignment of RBAC roles. Use a fresh name for another run.
