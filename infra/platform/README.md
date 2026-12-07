# Platform

Everything the data platform needs, deployed **only by GitHub Actions** ([terraform-platform.yml](../../.github/workflows/terraform-platform.yml)) into the resource group `rg-nlwind-dev` created by [bootstrap](../bootstrap/README.md).

| Event | Job | Identity | What happens |
|---|---|---|---|
| Pull request to `main` | `plan` | `id-nlwind-github-plan` (Reader) | fmt, validate, plan. The plan appears in the run's summary. |
| Push / merge to `main` | `apply` | `id-nlwind-github-apply` | Waits for approval on the `prod` environment, then plan + apply |

Terraform logs in with OIDC through the `ARM_USE_OIDC`, `ARM_CLIENT_ID`, `ARM_TENANT_ID` and `ARM_SUBSCRIPTION_ID` environment variables.

## Current resources

- **Data lake:** an ADLS Gen2 storage account (hierarchical namespace, Entra ID access only) with containers `bronze`, `silver` and `gold`.
- **Ingestion Function** (`function.tf`): Python 3.11 on a Flex Consumption plan, with its own host storage account and a user-assigned identity. That identity may write only to `bronze`. The code is in [src/ingestion](../../src/ingestion) and is deployed by [function-ingestion.yml](../../.github/workflows/function-ingestion.yml).
- **Monitoring** (`monitoring.tf`): Log Analytics (capped at 0.1 GB/day) with workspace-based Application Insights.
- **Databricks** (`databricks.tf`): a Premium workspace (`dbw-nlwind-dev`) and an access connector (`dbac-nlwind-dev`). The connector's system-assigned identity has Storage Blob Data Contributor on the lake; Unity Catalog uses it as its storage credential. No NAT Gateway (`no_public_ip = false`); jobs run on serverless compute.

## Variables

- `env/dev.tfvars` is committed and holds non-secret settings.
- State backend settings come from GitHub variables at `terraform init`.

## Provider lock file

Generate it once locally for both the Linux runners and Windows, then commit `.terraform.lock.hcl`:

```powershell
terraform init -backend=false
```

```powershell
terraform providers lock -platform=linux_amd64 -platform=windows_amd64
```
