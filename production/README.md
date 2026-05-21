# OneLake-Snowflake Iceberg: Production Deployment Guide

## Overview

This project connects **Microsoft Fabric OneLake** (D365 Finance & Operations data synced via Synapse Link) to **Snowflake** using **Apache Iceberg** tables through a catalog-linked database. Snowflake reads Iceberg metadata from OneLake's REST catalog endpoint, providing near-real-time access to D365 FnO data without data movement.

### Architecture

```
D365 Finance & Operations
        │
        ▼ (Synapse Link)
Microsoft Fabric Lakehouse (OneLake)
        │
        ▼ (Iceberg REST Catalog)
Snowflake Catalog Integration (IRC)
        │
        ▼ (External Volume)
Catalog-Linked Database (SNOWFLAKEONELAKELAKEHOUSE_CLDB)
        │
        ├── dbt transformations (DBT_DE_ROLE)
        ├── MCP service queries (ICEBERG_ERP_MCP_ROLE)
        └── Analytics / Reporting (ANALYTICS_ENGINEER, RL_D365_ERP_READER)
```

## Prerequisites

| Requirement | Details |
|---|---|
| **Snowflake Role** | `ACCOUNTADMIN` (for initial setup) |
| **Snowflake Warehouse** | `WH_MCP_COMPUTE` or `WH_ICEBERG_DEV` |
| **Azure Entra App** | App Registration with client secret and `https://storage.azure.com/.default` scope |
| **Fabric Workspace** | Lakehouse with D365 FnO tables synced via Synapse Link |
| **Fabric Permissions** | Snowflake's service principal must be **Contributor** on the Fabric Workspace |
| **Database** | `PRD_EDW_STG` must exist (for registry schema) |

## Deployment Order

Execute scripts **in numerical order**. Each script's header documents its prerequisites.

| Step | Script | Purpose | Role |
|---|---|---|---|
| 0 | `000_deploy_variables.sql` | Set session variables (secrets as placeholders) | ACCOUNTADMIN |
| 1 | `001_create_catalog_integration.sql` | Create Iceberg REST Catalog integration | ACCOUNTADMIN |
| 2 | `002_create_external_volume.sql` | Create external volume + get Azure consent URL | ACCOUNTADMIN |
| — | **Manual step** | Click consent URL, add Snowflake app as Contributor in Fabric | — |
| 3 | `003_create_catalog_linked_database.sql` | Create catalog-linked database | ACCOUNTADMIN |
| 4 | `004_create_schema_and_role.sql` | Create `ICEBERG_FNO` schema + `ICEBERG_ADMIN_ROLE` | ACCOUNTADMIN |
| 5 | `005_create_registry_table.sql` | Create `FNOTABLE_REGISTRY` table | ICEBERG_ADMIN_ROLE |
| 6 | `006_create_refresh_procedure.sql` | Create `SP_REFRESH_ICEBERG_TABLES()` | ACCOUNTADMIN |
| 7 | `007_enable_auto_refresh.sql` | Enable auto-refresh on all Iceberg tables | ACCOUNTADMIN |
| 8 | `008_grant_role_access.sql` | Grant access to all consumer roles | ACCOUNTADMIN |
| 9 | `009_manual_refresh_all_tables.sql` | Emergency manual refresh (run on-demand only) | ACCOUNTADMIN |

## Key Objects Created

| Object | Type | Location |
|---|---|---|
| `SnowflakeOneLakeLakehouse_IRC_INT` | Catalog Integration | Account-level |
| `SnowflakeOneLakeLakehouse_IRC_EXTERNAL_VOLUME` | External Volume | Account-level |
| `SNOWFLAKEONELAKELAKEHOUSE_CLDB` | Catalog-Linked Database | Account-level |
| `PRD_EDW_STG.ICEBERG_FNO` | Schema | `PRD_EDW_STG` |
| `PRD_EDW_STG.ICEBERG_FNO.FNOTABLE_REGISTRY` | Table | `PRD_EDW_STG.ICEBERG_FNO` |
| `PRD_EDW_STG.ICEBERG_FNO.SP_REFRESH_ICEBERG_TABLES` | Procedure | `PRD_EDW_STG.ICEBERG_FNO` |
| `ICEBERG_ADMIN_ROLE` | Role | Account-level |

## Roles & Permissions

| Role | Purpose | Access Level |
|---|---|---|
| `ICEBERG_ADMIN_ROLE` | Registry management + refresh operations | DML on registry, USAGE on procedure, SELECT on Iceberg tables |
| `ICEBERG_ERP_MCP_ROLE` | MCP service account | SELECT + OPERATE on Iceberg tables |
| `RL_READ_ICEBERG_ERP` | Read-only ERP access | SELECT on all Iceberg tables |
| `DBT_DE_ROLE` | dbt transformations | SELECT on all Iceberg tables |
| `DEVELOPER` / `RL_DEVELOPER` | Development access | SELECT on all Iceberg tables |
| `ANALYTICS_ENGINEER` | Analytics workloads | SELECT on all Iceberg tables |
| `RL_D365_ERP_READER` | D365 ERP consumers | SELECT on all Iceberg tables |

### Important: Future Grants vs Existing Grants

Future grants (`ON FUTURE TABLES`) only apply to objects created **after** the grant is established. Script `008` includes both:
- `GRANT ... ON ALL ICEBERG TABLES` — covers existing tables
- `GRANT ... ON FUTURE ICEBERG TABLES` — covers tables created later

Both are required for complete coverage.

## Troubleshooting

### "The parquet file was inaccessible"

**Cause:** OneLake compaction removed old parquet files before Snowflake's auto-refresh picked up the new metadata.

**Immediate fix:**
```sql
CALL PRD_EDW_STG.ICEBERG_FNO.SP_REFRESH_ICEBERG_TABLES();
```
Or run `009_manual_refresh_all_tables.sql` for a full manual refresh.

**Permanent fix (Fabric side):**
Increase `delta.deletedFileRetentionDuration` in the lakehouse table properties to give Snowflake more time to pick up changes.

### Auto-refresh not working

```sql
-- Check auto-refresh status per table
SHOW ICEBERG TABLES IN DATABASE SNOWFLAKEONELAKELAKEHOUSE_CLDB;
SELECT "name", "auto_refresh_status" FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

-- Check catalog integration refresh interval
DESCRIBE CATALOG INTEGRATION SNOWFLAKEONELAKELAKEHOUSE_IRC_INT;

-- Check refresh history for a specific table
SELECT * FROM TABLE(INFORMATION_SCHEMA.ICEBERG_TABLE_SNAPSHOT_REFRESH_HISTORY(
    TABLE_NAME => '<table_name>'
));
```

### Role cannot access a table

Verify grants:
```sql
SHOW GRANTS ON ICEBERG TABLE SNOWFLAKEONELAKELAKEHOUSE_CLDB."dbo"."<table_name>";
SHOW GRANTS TO ROLE <role_name>;
```

If the table was created after the initial `ON ALL` grant but before `ON FUTURE` was set, re-run:
```sql
GRANT SELECT ON ALL ICEBERG TABLES IN SCHEMA SNOWFLAKEONELAKELAKEHOUSE_CLDB."dbo" TO ROLE <role_name>;
```

## Security Notes

- **Never commit secrets** to version control. Script `000` uses placeholders.
- The refresh procedure uses `EXECUTE AS OWNER` (ACCOUNTADMIN) because externally managed Iceberg tables require OWNERSHIP for `ALTER ... REFRESH`.
- Consumer roles are granted **SELECT only** — no write access to Iceberg tables.
- Rotate the Azure OAuth client secret periodically and update the catalog integration accordingly.
