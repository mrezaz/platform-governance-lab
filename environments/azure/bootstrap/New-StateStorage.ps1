param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9]{3,24}$')][string]$AccountName,
    [Parameter(Mandatory)][guid]$SubscriptionId
)

$ErrorActionPreference = 'Stop'
$group = 'rg-platform-dev-tfstate'

function Invoke-BootstrapAzure {
    $result = az @args --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw "Azure CLI failed at $($args[0]) $($args[1]). Inspect partial resources before retrying." }
    return $result
}

$context = Invoke-BootstrapAzure account show -o json | ConvertFrom-Json
if ($context.id -ne $SubscriptionId.ToString() -or $context.state -ne 'Enabled' -or $context.user.type -ne 'user') {
    throw 'Select the intended enabled subscription with a user login first.'
}
$user = Invoke-BootstrapAzure ad signed-in-user show --query id -o tsv
if (!$user) { throw 'Missing signed-in user.' }
if ((Invoke-BootstrapAzure group exists -n $group --subscription $SubscriptionId -o tsv) -ne 'false') {
    throw 'State group already exists. Inspect it and reuse the original backend.'
}
if ((Invoke-BootstrapAzure storage account check-name -n $AccountName --query nameAvailable -o tsv) -ne 'true') {
    throw 'Choose an unused storage account name.'
}

$target = @('--subscription', $SubscriptionId.ToString(), '--resource-group', $group)
Invoke-BootstrapAzure group create --subscription $SubscriptionId -n $group -l australiaeast --tags purpose=tfstate -o none
$accountId = Invoke-BootstrapAzure storage account create @target -n $AccountName -l australiaeast `
    --kind StorageV2 --sku Standard_LRS --https-only true --min-tls-version TLS1_2 `
    --allow-blob-public-access false --allow-shared-key-access false --tags purpose=tfstate --query id -o tsv
if (!$accountId) { throw 'Missing storage account ID.' }
Invoke-BootstrapAzure storage account blob-service-properties update @target --account-name $AccountName `
    --enable-versioning true --enable-delete-retention true --delete-retention-days 14 `
    --enable-container-delete-retention true --container-delete-retention-days 14 -o none
Invoke-BootstrapAzure storage container-rm create @target --storage-account $AccountName --name tfstate --public-access off -o none
$scope = "$accountId/blobServices/default/containers/tfstate"
Invoke-BootstrapAzure role assignment create --subscription $SubscriptionId --assignee-object-id $user `
    --assignee-principal-type User --role 'Storage Blob Data Contributor' --scope $scope -o none
Write-Output 'State storage created. Wait for role propagation and inspect the container before initializing Terraform.'
