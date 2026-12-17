terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "storagetfstate317794"
    container_name       = "tfstate"
    key                  = "prod.terraform.tfstate"

    use_azuread_auth = true
  }
}