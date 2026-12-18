# ---------------------------------------------------------------------------
# Azure Databricks: workspace + access connector for Unity Catalog.
# Jobs will use serverless compute.
# ---------------------------------------------------------------------------

resource "azurerm_databricks_workspace" "this" {
  name                = "dbw-${var.project}-${var.environment}"
  resource_group_name = data.azurerm_resource_group.platform.name
  location            = local.location

  # Premium is required for Unity Catalog.
  sku = "premium"

  # Databricks creates and locks this resource group itself (classic compute
  # VNet, DBFS root storage).
  managed_resource_group_name = "rg-${var.project}-${var.environment}-databricks-managed"

  public_network_access_enabled = true

  custom_parameters {
    # In a company: true + VNet injection + private endpoints but here because of the cost issue,
    # I intentioally chose to not have them.
    no_public_ip = false
  }

  tags = local.tags
}

# The identity Unity Catalog uses to reach the lake (a "storage credential").
# System-assigned: it lives and dies with the connector; no secrets anywhere.
resource "azurerm_databricks_access_connector" "lake" {
  name                = "dbac-${var.project}-${var.environment}"
  resource_group_name = data.azurerm_resource_group.platform.name
  location            = local.location

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# Read bronze, write silver/gold. Unity Catalog grants decide per table who
# may do what; this role only lets Databricks reach the storage at all.
resource "azurerm_role_assignment" "databricks_lake" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.lake.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

# Unity Catalog checks that the connector's identity can read the connector resource itself before it registers the
# storage credential
resource "azurerm_role_assignment" "databricks_connector_self_reader" {
  scope                = azurerm_databricks_access_connector.lake.id
  role_definition_name = "Reader"
  principal_id         = azurerm_databricks_access_connector.lake.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}
