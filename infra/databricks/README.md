# Databricks (Unity Catalog)

Unity Catalog objects in the workspace `dbw-nlwind-dev`, deployed **only by GitHub Actions** ([terraform-databricks.yml](../../.github/workflows/terraform-databricks.yml)). It reads the outputs of [platform](../platform/README.md) (lake name, workspace URL, access connector) from the platform state.

```
metastore_azure_swedencentral        (account level, created by Databricks)
└── catalog nlwind_dev               managed storage: silver/uc_catalog
    ├── schema bronze                managed storage: bronze/uc
    │   └── volume open_meteo_raw    -> bronze/open_meteo (raw JSON from the Function)
    ├── schema silver                managed storage: silver/uc
    └── schema gold                  managed storage: gold/uc

storage credential sc_nlwind_dev_lake  -> access connector dbac-nlwind-dev
external locations el_nlwind_dev_{bronze,silver,gold} -> one per lake container
```

All objects are owned by the account group `uc-admins`.

| Event | Job | Identity | Databricks access |
|---|---|---|---|
| Pull request | `plan` with `-refresh=false` | `id-nlwind-github-plan` | none; compares code with state only |
| Merge to `main` | full `plan` + `apply` (after `prod` approval) | `id-nlwind-github-apply` | member of `uc-admins` (metastore admin, workspace admin) |

The Databricks provider logs in with `DATABRICKS_AUTH_TYPE=github-oidc-azure`: the same federated credential as Azure, no PAT or secret.
