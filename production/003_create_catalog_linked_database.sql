-- =============================================================================
-- 003_create_catalog_linked_database.sql
-- Creates the catalog-linked database that auto-discovers Iceberg tables
-- from the Microsoft Fabric OneLake Lakehouse via the IRC integration.
--
-- PREREQUISITES:
--   - Execute 000, 001, 002 first.
--   - Azure consent URL must be approved (Step 2 output).
--   - Snowflake's service principal must have Contributor on Fabric Workspace.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

CREATE DATABASE IF NOT EXISTS IDENTIFIER($snowflake_catalog_linked_db_name)
    LINKED_CATALOG = (
        CATALOG            = $snowflake_fabric_rest_catalog_integration_name,
        SYNC_INTERVAL_SECONDS = 30
    )
    EXTERNAL_VOLUME = $snowflake_fabric_external_volume
    COMMENT = 'Catalog-linked database for D365 FnO Iceberg tables from Microsoft Fabric OneLake';

-- ── Validate ────────────────────────────────────────────────────────────────
SELECT SYSTEM$GET_CATALOG_LINKED_DATABASE_CONFIG($snowflake_catalog_linked_db_name);
SELECT SYSTEM$CATALOG_LINK_STATUS($snowflake_catalog_linked_db_name);

-- ── Verify table discovery ──────────────────────────────────────────────────
SHOW ICEBERG TABLES IN DATABASE IDENTIFIER($snowflake_catalog_linked_db_name);
