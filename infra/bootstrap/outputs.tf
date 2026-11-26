output "tenant_id" {
  value = data.azurerm_client_config.current.tenant_id
}

output "subscription_id" {
  value = var.subscription_id
}

output "platform_resource_group" {
  value = azurerm_resource_group.platform.name
}

output "tfstate_resource_group" {
  value = azurerm_resource_group.tfstate.name
}

output "tfstate_storage_account" {
  value = azurerm_storage_account.tfstate.name
}

output "tfstate_container" {
  value = azurerm_storage_container.tfstate.name
}

output "github_plan_client_id" {
  description = "Client ID for pull-request (plan) jobs."
  value       = azurerm_user_assigned_identity.github_plan.client_id
}

output "github_apply_client_id" {
  description = "Client ID for jobs in the apply GitHub Environment."
  value       = azurerm_user_assigned_identity.github_apply.client_id
}

# Ready-to-run commands to store the values as GitHub Actions variables.
output "github_variable_commands" {
  value = <<-EOT
    gh variable set AZURE_TENANT_ID       --body "${data.azurerm_client_config.current.tenant_id}"
    gh variable set AZURE_SUBSCRIPTION_ID --body "${var.subscription_id}"
    gh variable set AZURE_CLIENT_ID_PLAN  --body "${azurerm_user_assigned_identity.github_plan.client_id}"
    gh variable set AZURE_CLIENT_ID_APPLY --body "${azurerm_user_assigned_identity.github_apply.client_id}"
    gh variable set TFSTATE_RESOURCE_GROUP  --body "${azurerm_resource_group.tfstate.name}"
    gh variable set TFSTATE_STORAGE_ACCOUNT --body "${azurerm_storage_account.tfstate.name}"
    gh variable set TFSTATE_CONTAINER       --body "${azurerm_storage_container.tfstate.name}"
  EOT
}
