# deploy INTO created resource group in bootstap.
data "azurerm_resource_group" "platform" {
  name = "rg-${var.project}-${var.environment}"
}

locals {
  location = data.azurerm_resource_group.platform.location

  tags = merge(
    {
      project     = var.project
      environment = var.environment
      managed_by  = "terraform"
      stack       = "platform"
    },
    var.tags,
  )
}

resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}
