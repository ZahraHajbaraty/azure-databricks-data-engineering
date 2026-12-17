output "catalog" {
  value = databricks_catalog.this.name
}

output "schemas" {
  value = [for s in databricks_schema.layer : "${s.catalog_name}.${s.name}"]
}

output "raw_volume_path" {
  description = "Read the raw JSON from notebooks/jobs under this path."
  value       = "/Volumes/${databricks_catalog.this.name}/${databricks_volume.open_meteo_raw.schema_name}/${databricks_volume.open_meteo_raw.name}"
}
