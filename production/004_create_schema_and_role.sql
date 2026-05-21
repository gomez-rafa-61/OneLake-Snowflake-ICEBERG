-- =============================================================================
-- 004_create_schema_and_role.sql
-- Creates the ICEBERG_FNO management schema and ICEBERG_ADMIN_ROLE with all
-- required grants for operating the registry and refresh procedure.
--
-- PREREQUISITES:
--   - Execute 000–003 first.
--   - Database PRD_EDW_STG must exist.
--   - Catalog-linked database (SNOWFLAKEONELAKELAKEHOUSE_CLDB) must exist.
--
-- Run as: ACCOUNTADMIN
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ── Schema ──────────────────────────────────────────────────────────────────
CREATE SCHEMA IF NOT EXISTS PRD_EDW_STG.ICEBERG_FNO
    COMMENT = 'Registry and procedures for Iceberg table management';

-- ── Role ────────────────────────────────────────────────────────────────────
CREATE ROLE IF NOT EXISTS ICEBERG_ADMIN_ROLE
    COMMENT = 'Manages FnO Iceberg table registry and refresh operations';

-- ── Warehouse ───────────────────────────────────────────────────────────────
GRANT USAGE ON WAREHOUSE WH_MCP_COMPUTE TO ROLE ICEBERG_ADMIN_ROLE;

-- ── Registry database (PRD_EDW_STG.ICEBERG_FNO) ────────────────────────────
GRANT USAGE ON DATABASE PRD_EDW_STG TO ROLE ICEBERG_ADMIN_ROLE;
GRANT USAGE ON SCHEMA  PRD_EDW_STG.ICEBERG_FNO TO ROLE ICEBERG_ADMIN_ROLE;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA PRD_EDW_STG.ICEBERG_FNO
    TO ROLE ICEBERG_ADMIN_ROLE;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON FUTURE TABLES IN SCHEMA PRD_EDW_STG.ICEBERG_FNO
    TO ROLE ICEBERG_ADMIN_ROLE;

GRANT USAGE
    ON ALL PROCEDURES IN SCHEMA PRD_EDW_STG.ICEBERG_FNO
    TO ROLE ICEBERG_ADMIN_ROLE;

GRANT USAGE
    ON FUTURE PROCEDURES IN SCHEMA PRD_EDW_STG.ICEBERG_FNO
    TO ROLE ICEBERG_ADMIN_ROLE;

-- ── Assign role to service account ──────────────────────────────────────────
GRANT ROLE ICEBERG_ADMIN_ROLE TO USER SVC_MCP_OAUTH;

-- ── Iceberg catalog-linked database (read-only for ICEBERG_ADMIN_ROLE) ─────
GRANT USAGE ON DATABASE SNOWFLAKEONELAKELAKEHOUSE_CLDB TO ROLE ICEBERG_ADMIN_ROLE;
GRANT USAGE ON SCHEMA  SNOWFLAKEONELAKELAKEHOUSE_CLDB."dbo" TO ROLE ICEBERG_ADMIN_ROLE;

GRANT SELECT
    ON ALL TABLES IN SCHEMA SNOWFLAKEONELAKELAKEHOUSE_CLDB."dbo"
    TO ROLE ICEBERG_ADMIN_ROLE;

GRANT SELECT
    ON FUTURE TABLES IN SCHEMA SNOWFLAKEONELAKELAKEHOUSE_CLDB."dbo"
    TO ROLE ICEBERG_ADMIN_ROLE;
