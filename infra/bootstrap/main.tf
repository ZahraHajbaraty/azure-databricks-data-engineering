data "azurerm_client_config" "current" {}

# used for Storage account names.
resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

# ---------------------------------------------------------------------------
# Resource groups
# ---------------------------------------------------------------------------

# Holds the Terraform state and the pipeline identities.
resource "azurerm_resource_group" "tfstate" {
  name     = "rg-${var.project}-tfstate"
  location = var.location
  tags     = var.tags
}

# Everything the pipeline deploys (storage, Function, Databricks, ...) goes
# here. The pipeline identities get rights on this group only.
resource "azurerm_resource_group" "platform" {
  name     = "rg-${var.project}-${var.environment}"
  location = var.location
  tags     = merge(var.tags, { stack = "platform", environment = var.environment })
}

# ---------------------------------------------------------------------------
# Remote state storage
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "tfstate" {
  name                     = "st${var.project}tf${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = azurerm_resource_group.tfstate.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false # Entra ID (RBAC) access only
  default_to_oauth_authentication = true

  blob_properties {
    versioning_enabled = true # recover from a corrupted state file

    delete_retention_policy {
      days = 14
    }

    container_delete_retention_policy {
      days = 14
    }
  }

  tags = var.tags
}

resource "azurerm_storage_container" "tfstate" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.tfstate.id
  container_access_type = "private"
}

# data-plane access to the state container to run the platform stack locally if ever needed.
resource "azurerm_role_assignment" "me_state" {
  scope                = azurerm_storage_container.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_role_assignment" "me_platform_blob_reader" {
  scope                = azurerm_resource_group.platform.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = data.azurerm_client_config.current.object_id
}
