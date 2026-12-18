# ---------------------------------------------------------------------------
# GitHub Actions -> Azure with OIDC (workload identity federation).
# ---------------------------------------------------------------------------

locals {
  github_issuer   = "https://token.actions.githubusercontent.com"
  github_audience = ["api://AzureADTokenExchange"]
  #   repo:<owner>@<owner_id>/<repo>@<repo_id>:...
  github_repo = "${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}"

  # Built-in role IDs the apply identity may hand out (see condition below).
  role_id_storage_blob_data_contributor  = "ba92f5b4-2d11-453d-a403-e96b0029c9fe"
  role_id_storage_blob_data_owner        = "b7e6dc6d-f1e8-4753-8033-0f276bb0955b" # Function host storage (timer locks)
  role_id_storage_table_data_contributor = "0a9a7e1f-b9d0-4cc4-a60d-0319b160aaa3" # Function host diagnostics
  role_id_key_vault_secrets_user         = "4633458b-17de-408a-b874-0445c86b69e6"
  role_id_key_vault_secrets_officer      = "b86a8fe4-44ce-4948-aee5-eccb2c155cd7"
  role_id_reader                         = "acdd72a7-3385-48ef-bd42-f606fba81ae7" # Databricks access connector reads itself

  assignable_role_ids = join(", ", [
    local.role_id_reader,
    local.role_id_storage_blob_data_contributor,
    local.role_id_storage_blob_data_owner,
    local.role_id_storage_table_data_contributor,
    local.role_id_key_vault_secrets_user,
    local.role_id_key_vault_secrets_officer,
  ])
}

# --- plan identity -----------------------------------------------------------

resource "azurerm_user_assigned_identity" "github_plan" {
  name                = "id-${var.project}-github-plan"
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = azurerm_resource_group.tfstate.location
  tags                = var.tags
}

resource "azurerm_federated_identity_credential" "github_pull_request" {
  name                      = "github-pull-request"
  user_assigned_identity_id = azurerm_user_assigned_identity.github_plan.id
  issuer                    = local.github_issuer
  audience                  = local.github_audience
  subject                   = "repo:${local.github_repo}:pull_request"
}

resource "azurerm_role_assignment" "plan_reader" {
  scope                = azurerm_resource_group.platform.id
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.github_plan.principal_id
}

resource "azurerm_role_definition" "terraform_plan_list" {
  name        = "${var.project}-terraform-plan-list"
  scope       = azurerm_resource_group.platform.id
  description = "List actions terraform plan needs on top of Reader. No write access."

  permissions {
    actions = [
      "Microsoft.Web/sites/config/list/action",
      "Microsoft.Web/sites/slots/config/list/action",
      "Microsoft.Web/sites/host/listkeys/action",
      "Microsoft.Storage/storageAccounts/listKeys/action",
      "Microsoft.OperationalInsights/workspaces/sharedKeys/action",
    ]
  }

  assignable_scopes = [azurerm_resource_group.platform.id]
}

resource "azurerm_role_assignment" "plan_list" {
  scope              = azurerm_resource_group.platform.id
  role_definition_id = azurerm_role_definition.terraform_plan_list.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.github_plan.principal_id
}

# Plan reads state and takes a lease (lock) on the blob, which needs write.
resource "azurerm_role_assignment" "plan_state" {
  scope                = azurerm_storage_container.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.github_plan.principal_id
}

# --- apply identity ----------------------------------------------------------

resource "azurerm_user_assigned_identity" "github_apply" {
  name                = "id-${var.project}-github-apply"
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = azurerm_resource_group.tfstate.location
  tags                = var.tags
}

resource "azurerm_federated_identity_credential" "github_environment" {
  name                      = "github-env-${var.github_apply_environment}"
  user_assigned_identity_id = azurerm_user_assigned_identity.github_apply.id
  issuer                    = local.github_issuer
  audience                  = local.github_audience
  subject                   = "repo:${local.github_repo}:environment:${var.github_apply_environment}"
}

resource "azurerm_role_assignment" "apply_contributor" {
  scope                = azurerm_resource_group.platform.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.github_apply.principal_id
}

resource "azurerm_role_assignment" "apply_state" {
  scope                = azurerm_storage_container.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.github_apply.principal_id
}

# The platform stack must grant roles
resource "azurerm_role_assignment" "apply_rbac_admin_constrained" {
  scope                = azurerm_resource_group.platform.id
  role_definition_name = "Role Based Access Control Administrator"
  principal_id         = azurerm_user_assigned_identity.github_apply.principal_id
  condition_version    = "2.0"
  condition            = <<-EOT
    (
      (
        !(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})
      )
      OR
      (
        @Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.assignable_role_ids}}
      )
    )
    AND
    (
      (
        !(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})
      )
      OR
      (
        @Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.assignable_role_ids}}
      )
    )
  EOT
}
