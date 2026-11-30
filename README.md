# azure-databricks-data-engineering

An end-to-end data platform on **Azure + Databricks**, built fully as code with **Terraform** and deployed by **GitHub Actions** using OIDC. It runs on a limited budget per month.

## Scenario: Dutch wind power vs. weather

How much does Dutch (offshore) wind production follow the wind speed, and what happens to day-ahead prices on windy days?

| Source | Data | Auth |
|---|---|---|
| [Open-Meteo](https://open-meteo.com/) | Hourly wind speed at 100 m height for Dutch wind farm locations (Borssele, Hollandse Kust) | none |
| [Energy-Charts API](https://api.energy-charts.info/) (Fraunhofer ISE) | NL generation by source, day-ahead prices | none |
| [ENTSO-E Transparency](https://transparency.entsoe.eu/) (later) | Official generation and price data | free token |

## Architecture

```
 GitHub Actions ──OIDC──► Entra ID ──► Terraform ──► Azure resources
                                                      │
 Azure Function (timer, Python) ──► ADLS Gen2 /bronze (raw JSON)
                                                      │
 Databricks Job (serverless, monthly) ──► Unity Catalog
        bronze ──► silver (typed, hourly, UTC) ──► gold (daily KPIs)
```

## Repository layout

```
infra/
  bootstrap/   one-time setup run locally: state storage, OIDC identities, budget
  platform/    lake, Key Vault, Function, Databricks, Unity Catalog
src/
  ingestion/   Azure Function code
  databricks/  notebooks / jobs, Databricks Asset Bundle
.github/workflows/  terraform plan on pull request, apply on main
```

## Cost guardrails

- Subscription limited budget per month with email alerts (created in bootstrap).
- Databricks runs as **serverless** jobs, and the Function uses a consumption-based plan.
- the workspace is deployed with `no_public_ip = false`. This is a deliberate portfolio trade-off. In production you would use VNet injection with NAT or a firewall, plus Private Link.
- Security choices: no shared keys on the state storage, OIDC instead of secrets, and least-privilege identities scoped to one resource group.
