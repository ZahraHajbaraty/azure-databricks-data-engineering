# Platform

Everything the data platform needs, deployed **only by GitHub Actions** ([terraform-platform.yml](../../.github/workflows/terraform-platform.yml)) into the resource group `rg-nlwind-dev` created by [bootstrap](../bootstrap/README.md).

| Event | Job | Identity | What happens |
|---|---|---|---|
| Pull request to `main` | `plan` | `id-nlwind-github-plan` (Reader) | fmt, validate, plan. The plan appears in the run's summary. |
| Push / merge to `main` | `apply` | `id-nlwind-github-apply` | Waits for approval on the `prod` environment, then plan + apply |

Terraform logs in with OIDC through the `ARM_USE_OIDC`, `ARM_CLIENT_ID`, `ARM_TENANT_ID` and `ARM_SUBSCRIPTION_ID` environment variables.

## Current resources

- **Data lake:** an ADLS Gen2 storage account (hierarchical namespace, Entra ID access only) with containers `bronze`, `silver` and `gold`.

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
