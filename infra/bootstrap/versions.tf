terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  # The state storage account has shared keys disabled, so data-plane
  # calls (creating the container) must use Entra ID auth.
  storage_use_azuread             = true
  resource_provider_registrations = "extended"
  features {}
}
