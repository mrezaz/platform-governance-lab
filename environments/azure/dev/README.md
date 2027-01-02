# Azure dev and remote state

Run these PowerShell steps from `environments/azure/dev`. Only this root uses Azure Blob Storage. The repository root keeps local state. Dev manages `rg-ai-dev`, a Standard Key Vault, a user-assigned managed identity and two vault-scoped role assignments. The workspace data account and private container are optional and enabled by default. Supply a unique `storage_account_name` in ignored `terraform.tfvars` even when skipping storage. Never use the backend account as the workspace account. Before planning, follow the [identity and vault setup](KEY-VAULT.md).

## Reconcile before first initialization

Pause writers. Check the enabled personal subscription, active budget, recipients, inventory and current spend. [Azure charges](https://azure.microsoft.com/pricing/details/storage/blobs/) include storage and requests. [Old versions](https://learn.microsoft.com/azure/storage/blobs/versioning-overview) can accumulate indefinitely. Review them regularly. Budget alerts do not cap charges.

```powershell
az account show --query "{name:name,state:state}"
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
az group list --query "[].name"
az resource list --query "[].{group:resourceGroup,type:type}"
```

For a local installation, run these checks **before adding backend.tf**, using the previous local configuration and the same variables. Keep the original directory intact through migration. If already upgraded, inspect the local files in a protected copy with the previous configuration. Stop on errors, extra workspaces, missing resources or unexpected replacements. Investigate stale backups separately.

```powershell
terraform workspace list
terraform state list
..\bootstrap\Backup-LocalState.ps1
terraform plan -detailed-exitcode
```

The backup script covers default workspace files on Windows. It encrypts and verifies them outside Git with current-user DPAPI. Keep a separate encrypted recovery copy in an approved vault before losing the Windows profile. Record addresses and plan actions privately. Exit 0 means clean, 2 means changes and 1 means failure. Skip local-state steps only for a confirmed new installation.

## One-time bootstrap

For an existing backend, obtain its name from your private inventory and skip creation. For a new backend, choose a globally unique lowercase alphanumeric name. The script requires permission to create resources and assign roles. It refuses an existing group. Inspect partial failures before resuming manually.

```powershell
$name = Read-Host 'Dedicated state account name'
..\bootstrap\New-StateStorage.ps1 -SubscriptionId $env:ARM_SUBSCRIPTION_ID -AccountName $name
```

The CLI creates a separate Standard LRS StorageV2 account in `rg-platform-dev-tfstate`. There is no bootstrap Terraform state. Protect the account inventory and role assignments, restrict management access and consider a CanNotDelete lock. Versioning and 14-day container and blob soft delete cannot recover a deleted account. The public endpoint requires authenticated HTTPS, with TLS 1.2 minimum and shared keys disabled. The [backend](https://developer.hashicorp.com/terraform/language/backend/azurerm) uses Azure CLI with Entra and Storage Blob Data Contributor scoped to the private `tfstate` container.

## Select the correct state

Verify the account belongs to the expected subscription. For a returning operator set `$name` to the existing state account name. Wait for role propagation. An error or access denial is never evidence of an empty container.

```powershell
az storage account show -g rg-platform-dev-tfstate -n $name --query name
if ($LASTEXITCODE) { throw 'Check subscription and account' }
$blob = @('--account-name', $name, '--container-name', 'tfstate', '--auth-mode', 'login')
$key = 'dev/terraform.tfstate'
az storage blob list @blob --include dv --prefix $key --query "[].{name:name,version:versionId,deleted:deleted}"
if ($LASTEXITCODE) { throw 'Cannot inspect destination' }
Set-Content dev.tfbackend ('storage_account_name = "' + $name + '"') -Encoding ascii
```

Use exactly one initialization path with `backend.tf` present.

| Destination and source | Action |
| --- | --- |
| Empty destination, populated local state | Run `terraform init -migrate-state -backend-config=dev.tfbackend` and review the copy prompt. |
| Empty destination, verified empty or absent local state | Run `terraform init -reconfigure -backend-config=dev.tfbackend`. |
| Existing authoritative remote state, clean checkout | Run `terraform init -backend-config=dev.tfbackend`. |
| Both populated, unexpected history or deleted blob | Stop. Compare lineage, serial, inventory and backups before choosing recovery. |

Run `terraform state list` and `terraform plan -detailed-exitcode` again. Require identical addresses and intended actions. Discard old saved plans. Confirm persistence with `az storage blob show @blob -n $key --query properties.contentLength` and a fresh initialization from a clean checkout. Keep backend settings, IDs, state, backups, plans and credentials private.

## Verify contention

With writers paused and a verified existing blob, acquire a **finite** lease. Run the plan immediately. Expect a state lock error. Allow the lease to expire and repeat the plan normally. Never bypass locking or break another writer's lease.

```powershell
az storage blob lease acquire @blob -b $key --lease-duration 60 -o none
if ($LASTEXITCODE) { throw 'Lease unavailable' }
terraform plan -lock-timeout=0s -input=false
Start-Sleep -Seconds 65
terraform plan -detailed-exitcode
```

## Recovery and cleanup

1. Stop writers and preserve the current blob and version ID securely. For a stale Terraform lock verify the writer is gone before using `terraform force-unlock` with the matching lock ID.
2. Undelete a deleted container within retention. Inspect blob versions and promote the verified good version to current in Azure Storage Browser. For local backup recovery, use the same Windows profile and `[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($path), $null, 'CurrentUser')` after loading System.Security. Write bytes only to protected storage. Check lineage and serial before any reviewed state push. Never force a push.
3. Verify addresses and a fresh plan against Azure before resuming. For drift practice change the deployed group's owner tag, review the in-place repair and confirm a clean plan after applying.
4. To retire dev, protect workspace data first. Review `terraform plan -destroy -out=destroy.tfplan` and apply only that reviewed plan. Check for empty state and absence of the dev group. Follow [vault cleanup](KEY-VAULT.md#cleanup) to verify identity removal and soft deletion. Keep the backend for reuse.
5. Only when retiring the backend permanently, verify no other consumers, archive state and required versions independently, revoke the scoped role, remove any deletion lock and delete the dedicated state group last.

## Credential-free checks

From a clean checkout run `terraform init -backend=false -lockfile=readonly`, `terraform validate` and `terraform test` with Terraform 1.17.3 as in CI. Mock tests do not verify live access or blob leases.
