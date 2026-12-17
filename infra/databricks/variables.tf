variable "project" {
  description = "Must match infra/bootstrap and infra/platform."
  type        = string
  default     = "nlwind"
}

variable "environment" {
  description = "Environment name; also selects the platform state file."
  type        = string
}

variable "lake_layers" {
  description = "Medallion layers; one lake container and one schema each."
  type        = list(string)
  default     = ["bronze", "silver", "gold"]
}

variable "uc_admin_group" {
  description = "Account-level group that owns the Unity Catalog objects."
  type        = string
  default     = "uc-admins"
}

# the pipeline passes them as TF_VAR_* from GitHub variables.
variable "tfstate_resource_group" {
  type = string
}

variable "tfstate_storage_account" {
  type = string
}

variable "tfstate_container" {
  type = string
}
