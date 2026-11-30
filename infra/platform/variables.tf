variable "project" {
  description = "match infra/bootstrap."
  type        = string
  default     = "nlwind"
}

variable "environment" {
  description = "Environment name (must match the platform resource group created by infra/bootstrap)."
  type        = string
}

variable "lake_layers" {
  description = "Medallion layers; one container each in the data lake."
  type        = list(string)
  default     = ["bronze", "silver", "gold"]
}

variable "tags" {
  description = "Extra tags applied to every resource."
  type        = map(string)
  default     = {}
}
