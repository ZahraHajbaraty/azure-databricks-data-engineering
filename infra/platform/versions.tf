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

  # Remote state in the storage account created by infra/bootstrap.
  # resource_group_name, storage_account_name and container_name are passed
  # at `terraform init -backend-config=...` time (GitHub variables), so no
  # environment-specific values are hard-coded here.
  backend "azurerm" {
    key              = "platform/dev.tfstate"
    use_azuread_auth = true # shared keys are disabled on the state account
  }
}

# Authentication comes from environment variables set by the pipeline:
#   ARM_USE_OIDC=true, ARM_CLIENT_ID, ARM_TENANT_ID, ARM_SUBSCRIPTION_ID
provider "azurerm" {
  storage_use_azuread = true

  # The pipeline identities only have rights on one resource group, so they
  # cannot register resource providers. Bootstrap already did that.
  resource_provider_registrations = "none"

  features {
    storage {
      # Manage storage only through the management plane (ARM). The plan
      # identity is a plain Reader and has no data-plane (blob/queue) rights.
      data_plane_available = false
    }
  }
}
