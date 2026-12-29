# Azure development sandbox

This root manages one empty `rg-ai-dev` group. The local lab uses a different state file. The Azure root mirrors its development defaults directly to keep the plan to one resource. Changes to the lab module do not automatically change Azure.

## Before creating the group

Use a personal subscription. Review current spend and confirm an active subscription budget with enabled alerts and a recipient. [Budget alerts](https://learn.microsoft.com/azure/cost-management-billing/costs/tutorial-acm-create-budgets) do not cap spending. Keep the group empty.

Run these PowerShell commands from this directory. Inspect the account locally. Keep IDs, email addresses, state and plan files private.

```powershell
az account show --query "{subscription:name,state:state}"
$env:ARM_SUBSCRIPTION_ID = az account show --query id -o tsv
$scope = "/subscriptions/$env:ARM_SUBSCRIPTION_ID"
$me = az ad signed-in-user show --query id -o tsv
az role assignment list --assignee $me --scope $scope --include-inherited --include-groups --query "[].roleDefinitionName"
az rest --url "https://management.azure.com$scope/providers/Microsoft.Authorization/permissions?api-version=2022-04-01" --query "value[].{allow:actions,except:notActions}"
az group list --query "[].name"
az resource list --query "[].type"
az group exists --name rg-ai-dev
terraform init -lockfile=readonly
terraform validate
terraform providers
```

Confirm the subscription is enabled, old Cloud Shell resources are gone, the group is absent and effective permissions include resource group read, write and delete. CI validates configuration without Azure credentials. It cannot verify access.

## Deploy, detect drift and clean up

Run each step separately. Stop if a command fails or the plan differs from the expected actions. A plan with `-detailed-exitcode` returns 0 for no changes, 2 for changes and 1 for an error.

```powershell
# Expect only one creation. Review the name, region and three tags.
terraform plan -out=create.tfplan
terraform apply create.tfplan
terraform plan -detailed-exitcode

# Expect only an in-place change restoring the owner tag.
az group update --name rg-ai-dev --set tags.owner=drift-test --query tags
terraform plan -out=repair.tfplan
terraform apply repair.tfplan
terraform plan -detailed-exitcode

# Continue only if the group is empty and the plan deletes only rg-ai-dev.
az resource list --resource-group rg-ai-dev --query "[].type"
terraform plan -destroy -out=destroy.tfplan
terraform apply destroy.tfplan
az group exists --name rg-ai-dev
```

The final Azure check should return `false`. Keep the same working directory and local state throughout the exercise.
