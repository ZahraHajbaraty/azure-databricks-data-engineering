# Read the outputs of the platform stack (lake name, workspace URL, access
# connector) instead of copying them by hand.
data "terraform_remote_state" "platform" {
  backend = "azurerm"
  config = {
    resource_group_name  = var.tfstate_resource_group
    storage_account_name = var.tfstate_storage_account
    container_name       = var.tfstate_container
    key                  = "platform/${var.environment}.tfstate"
    use_azuread_auth     = true
  }
}

locals {
  platform            = data.terraform_remote_state.platform.outputs
  workspace_url       = local.platform.databricks_workspace_url
  access_connector_id = local.platform.databricks_access_connector_id
  lake_account        = local.platform.lake_storage_account

  catalog_name = "${var.project}_${var.environment}" # nlwind_dev

  # abfss://<container>@<account>.dfs.core.windows.net/
  layer_url = {
    for layer in var.lake_layers :
    layer => "abfss://${layer}@${local.lake_account}.dfs.core.windows.net/"
  }
}
