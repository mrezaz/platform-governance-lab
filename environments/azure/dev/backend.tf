terraform {
  backend "azurerm" {
    # Supply storage_account_name via an ignored dev.tfbackend file.
    container_name   = "tfstate"
    key              = "dev/terraform.tfstate"
    use_cli          = true
    use_azuread_auth = true
  }
}
