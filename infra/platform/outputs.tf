output "resource_group" {
  value = data.azurerm_resource_group.platform.name
}

output "lake_storage_account" {
  value = azurerm_storage_account.lake.name
}

output "lake_dfs_endpoint" {
  description = "ADLS Gen2 endpoint (abfss://<container>@<account>.dfs.core.windows.net/)."
  value       = azurerm_storage_account.lake.primary_dfs_endpoint
}

output "function_app_name" {
  description = "Set as GitHub variable FUNCTION_APP_NAME for the code deploy workflow."
  value       = azurerm_function_app_flex_consumption.ingestion.name
}

output "lake_containers" {
  value = [for c in azurerm_storage_container.layer : c.name]
}

output "databricks_workspace_url" {
  description = "Open this URL to log in to the Databricks workspace."
  value       = "https://${azurerm_databricks_workspace.this.workspace_url}"
}

output "databricks_workspace_resource_id" {
  value = azurerm_databricks_workspace.this.id
}

output "databricks_access_connector_id" {
  description = "Used for the Unity Catalog storage credential."
  value       = azurerm_databricks_access_connector.lake.id
}
