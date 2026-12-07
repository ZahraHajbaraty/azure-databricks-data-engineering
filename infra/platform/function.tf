# ---------------------------------------------------------------------------
# Ingestion Function: Python, Flex Consumption plan (pay per execution). A timer trigger pulls Open-Meteo wind data into
# lake/bronze. Everything authenticates with one user-assigned managed
# ---------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "func" {
  name                = "id-${var.project}-${var.environment}-func"
  resource_group_name = data.azurerm_resource_group.platform.name
  location            = local.location
  tags                = local.tags
}

# --- Host storage: Functions runtime state (timer locks) + code packages -----

resource "azurerm_storage_account" "func" {
  name                     = "st${var.project}${var.environment}func${random_string.suffix.result}"
  resource_group_name      = data.azurerm_resource_group.platform.name
  location                 = local.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true

  tags = local.tags
}

resource "azurerm_storage_container" "func_deployments" {
  name                  = "deployments"
  storage_account_id    = azurerm_storage_account.func.id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "func_host_blob" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# Host writes diagnostic events to Table Storage.
resource "azurerm_role_assignment" "func_host_table" {
  scope                = azurerm_storage_account.func.id
  role_definition_name = "Storage Table Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# Least privilege on the lake: write to bronze only.
resource "azurerm_role_assignment" "func_lake_bronze" {
  scope                = azurerm_storage_container.layer["bronze"].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.func.principal_id
}

# Plan + app

resource "azurerm_service_plan" "func" {
  name                = "asp-${var.project}-${var.environment}-func"
  resource_group_name = data.azurerm_resource_group.platform.name
  location            = local.location
  os_type             = "Linux"
  sku_name            = "FC1" # Flex Consumption
  tags                = local.tags
}

resource "azurerm_function_app_flex_consumption" "ingestion" {
  name                = "func-${var.project}-${var.environment}-ingest-${random_string.suffix.result}"
  resource_group_name = data.azurerm_resource_group.platform.name
  location            = local.location
  service_plan_id     = azurerm_service_plan.func.id

  runtime_name           = "python"
  runtime_version        = "3.11"
  instance_memory_in_mb  = 2048
  maximum_instance_count = 40

  # Where deployed code packages live, read with the managed identity.
  storage_container_type            = "blobContainer"
  storage_container_endpoint        = "${azurerm_storage_account.func.primary_blob_endpoint}${azurerm_storage_container.func_deployments.name}"
  storage_authentication_type       = "UserAssignedIdentity"
  storage_user_assigned_identity_id = azurerm_user_assigned_identity.func.id

  https_only                                     = true
  webdeploy_publish_basic_authentication_enabled = false

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.func.id]
  }

  site_config {
    application_insights_connection_string = azurerm_application_insights.main.connection_string

    # portal's Code + Test / Test/Run call the app from browser.
    # the portal origin still needs a function/master key.
    cors {
      allowed_origins = ["https://portal.azure.com"]
    }
  }

  app_settings = {
    # Identity-based host storage
    "AzureWebJobsStorage__accountName" = azurerm_storage_account.func.name
    "AzureWebJobsStorage__credential"  = "managedidentity"
    "AzureWebJobsStorage__clientId"    = azurerm_user_assigned_identity.func.client_id

    "AZURE_CLIENT_ID"  = azurerm_user_assigned_identity.func.client_id
    "LAKE_ACCOUNT_URL" = azurerm_storage_account.lake.primary_blob_endpoint
    "LAKE_CONTAINER"   = "bronze"
  }

  tags = local.tags

  depends_on = [
    azurerm_role_assignment.func_host_blob,
    azurerm_role_assignment.func_host_table,
    azurerm_role_assignment.func_lake_bronze,
  ]

  lifecycle {
    # Azure adds this tag itself when Application Insights is linked to the
    # app. Without ignoring it, every plan wants to remove it (a perpetual
    # "1 to change").
    ignore_changes = [
      tags["hidden-link: /app-insights-resource-id"],
    ]
  }
}
