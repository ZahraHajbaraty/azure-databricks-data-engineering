# ---------------------------------------------------------------------------
# Data lake: ADLS Gen2 (= StorageV2 with hierarchical namespace).
# One container per medallion layer. Costs cents per month at this size.
# ---------------------------------------------------------------------------

resource "azurerm_storage_account" "lake" {
  name                     = "st${var.project}${var.environment}lake${random_string.suffix.result}"
  resource_group_name      = data.azurerm_resource_group.platform.name
  location                 = local.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  access_tier              = "Hot"
  is_hns_enabled           = true # hierarchical namespace = ADLS Gen2

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false # Entra ID (RBAC) access only
  default_to_oauth_authentication = true

  tags = local.tags
}

# Created through the management plane (storage_account_id), so the
# pipeline needs no data-plane rights to manage them.
resource "azurerm_storage_container" "layer" {
  for_each = toset(var.lake_layers)

  name                  = each.value
  storage_account_id    = azurerm_storage_account.lake.id
  container_access_type = "private"
}
