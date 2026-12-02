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
