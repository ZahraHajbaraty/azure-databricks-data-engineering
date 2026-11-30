# Bootstrap

One-time setup, run **locally by a subscription Owner**. Everything after this runs from GitHub Actions.

## What it creates

| Resource | Purpose |
|---|---|
| `rg-nlwind-tfstate` | Holds the Terraform state and the pipeline identities |
| `rg-nlwind-dev` | The only resource group the pipeline may deploy into |
| `stnlwindtf<random>` + container `tfstate` | Remote state. Shared keys disabled, Entra ID access only, blob versioning on |
| `id-nlwind-github-plan` | Managed identity for pull-request jobs: **Reader** on `rg-nlwind-dev` |
| `id-nlwind-github-apply` | Managed identity for `main` jobs in the `prod` GitHub Environment: **Contributor** plus a **constrained RBAC Administrator** role on `rg-nlwind-dev` |
| Federated credentials | Trust GitHub OIDC tokens for exactly `repo:ZahraHajbaraty/azure-databricks-data-engineering:pull_request` and `…:environment:prod` |
| Subscription budget | €10/month, alerts at 50/80/100% actual and 100% forecast |

### Why federated credentials (OIDC) and not a client secret

GitHub issues a short-lived token for each job. Entra ID exchanges it for an Azure token only if the token's `subject` matches the credential exactly. No secret is stored, so there is nothing to leak or rotate. It is the Azure equivalent of GCP Workload Identity Federation.

### Why a constrained RBAC Administrator

The platform stack has to grant roles, for example Databricks' access connector needs *Storage Blob Data Contributor* on the data lake. Owner or User Access Administrator would also let the pipeline grant itself Owner. The ABAC condition in [identity.tf](identity.tf) limits it to assigning or removing three data-plane roles, and only inside the platform resource group.

## Prerequisites

Install these once:

```powershell
winget install Hashicorp.Terraform
```

```powershell
winget install Microsoft.AzureCLI
```

## Run it

```powershell
az login
```

```powershell
az account set --subscription "<your-subscription-id>"
```

```powershell
cd infra/bootstrap
```

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`: set `subscription_id` and your email in `budget_contact_emails`.

```powershell
terraform init
```

```powershell
terraform plan -out tfplan
```

Expect 16 resources to add and nothing to change or destroy.

```powershell
terraform apply tfplan
```

Then store the outputs as GitHub Actions variables. The output `github_variable_commands` prints ready-made `gh variable set …` commands. The values are IDs, not secrets.

```powershell
terraform output -raw github_variable_commands
```

Finally, in GitHub go to **Settings → Environments → New environment `prod`** and add yourself as a *required reviewer*.

## State of this stack

Bootstrap keeps its own state **locally** (`terraform.tfstate`, git-ignored), because it creates the remote state storage. Keep a backup of that file. Optionally, migrate it into the storage account by adding a backend block and running `terraform init -migrate-state`.
