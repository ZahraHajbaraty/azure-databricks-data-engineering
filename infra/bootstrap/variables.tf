variable "subscription_id" {
  description = "Azure subscription ID to deploy into."
  type        = string
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "westeurope"
}

variable "project" {
  description = "Short project name used in resource names (lowercase letters and digits only)."
  type        = string
  default     = "nlwind"

  validation {
    condition     = can(regex("^[a-z0-9]{3,10}$", var.project))
    error_message = "project must be 3-10 lowercase letters or digits."
  }
}

variable "environment" {
  description = "Environment name of the platform resource group the pipeline deploys into."
  type        = string
  default     = "dev"
}

variable "github_owner" {
  description = "GitHub user or organization that owns the repository."
  type        = string
  default     = "ZahraHajbaraty"
}

variable "github_repo" {
  description = "GitHub repository name."
  type        = string
  default     = "azure-databricks-data-engineering"
}

variable "github_owner_id" {
  description = "Numeric ID of the GitHub owner (part of the OIDC subject claim)."
  type        = string
  default     = "163210490"
}

variable "github_repo_id" {
  description = "Numeric ID of the GitHub repository (part of the OIDC subject claim)."
  type        = string
  default     = "1472051503"
}

variable "github_apply_environment" {
  description = "GitHub Environment whose jobs may run terraform apply."
  type        = string
  default     = "prod"
}

variable "budget_amount" {
  description = "Monthly subscription budget in the billing currency (EUR)."
  type        = number
  default     = 10
}

variable "budget_start_date" {
  description = "First day of the month the budget starts, RFC3339 (e.g. 2026-11-01T00:00:00Z)."
  type        = string
  default     = "2026-11-01T00:00:00Z"
}

variable "budget_contact_emails" {
  description = "Email addresses that receive budget alerts."
  type        = list(string)
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default = {
    project    = "nlwind"
    managed_by = "terraform"
    stack      = "bootstrap"
  }
}
