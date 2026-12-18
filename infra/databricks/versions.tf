terraform {
  required_version = ">= 1.9.0"

  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.70"
    }
  }

  # Same state storage as the platform stack, separate state file.
  backend "azurerm" {
    key              = "databricks/dev.tfstate"
    use_azuread_auth = true
  }
}

# Workspace-level provider.
provider "databricks" {
  host = local.workspace_url
}
