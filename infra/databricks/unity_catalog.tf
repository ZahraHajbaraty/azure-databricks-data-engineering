# ---------------------------------------------------------------------------
# Unity Catalog on top of the lake.
#
#   storage credential  -> the access connector's managed identity
#   external locations  -> one per lake container (bronze, silver, gold)
#   catalog nlwind_dev  -> schemas bronze / silver / gold
#   volume              -> the raw Open-Meteo JSON written by the Function
#
# Everything is owned by the uc-admins group, so both people (UI) and the
# pipeline (Terraform) can manage it, and no single identity is the owner.
# ---------------------------------------------------------------------------

resource "databricks_storage_credential" "lake" {
  name    = "sc_${var.project}_${var.environment}_lake"
  comment = "Access connector identity for the ${var.project} ${var.environment} lake. Managed by Terraform."
  owner   = var.uc_admin_group

  azure_managed_identity {
    access_connector_id = local.access_connector_id
  }
}

resource "databricks_external_location" "layer" {
  for_each = local.layer_url

  name            = "el_${var.project}_${var.environment}_${each.key}"
  url             = each.value
  credential_name = databricks_storage_credential.lake.name
  comment         = "Lake container ${each.key}. Managed by Terraform."
  owner           = var.uc_admin_group
}

# The metastore has no storage of its own, so the catalog and its schemas
# say where their managed tables live: in our lake, one container per layer.
resource "databricks_catalog" "this" {
  name         = local.catalog_name
  comment      = "Dutch offshore wind data, medallion architecture. Managed by Terraform."
  owner        = var.uc_admin_group
  storage_root = "${local.layer_url["silver"]}uc_catalog"

  depends_on = [databricks_external_location.layer]
}

resource "databricks_schema" "layer" {
  for_each = local.layer_url

  catalog_name = databricks_catalog.this.name
  name         = each.key
  comment      = "${title(each.key)} layer. Managed by Terraform."
  owner        = var.uc_admin_group
  storage_root = "${each.value}uc"
}

# Raw files as a governed volume: /Volumes/nlwind_dev/bronze/open_meteo_raw/...
# The Function keeps writing with plain ADLS paths; Databricks reads through
# Unity Catalog. Must not overlap with the schema's managed storage (bronze/uc).
resource "databricks_volume" "open_meteo_raw" {
  catalog_name     = databricks_catalog.this.name
  schema_name      = databricks_schema.layer["bronze"].name
  name             = "open_meteo_raw"
  volume_type      = "EXTERNAL"
  storage_location = "${local.layer_url["bronze"]}open_meteo"
  comment          = "Raw Open-Meteo JSON from the ingestion Function. Managed by Terraform."
  owner            = var.uc_admin_group
}
