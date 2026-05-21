-- =============================================================================
-- 005_create_registry_table.sql
-- Creates the FNOTABLE_REGISTRY table in PRD_EDW_STG.ICEBERG_FNO.
-- This table tracks all D365 FnO entities synced to Iceberg tables.
--
-- PREREQUISITES:
--   - Execute 004_create_schema_and_role.sql first.
--
-- Run as: ICEBERG_ADMIN_ROLE (or ACCOUNTADMIN)
-- =============================================================================

USE ROLE ICEBERG_ADMIN_ROLE;
USE DATABASE PRD_EDW_STG;
USE SCHEMA ICEBERG_FNO;

CREATE TABLE IF NOT EXISTS FNOTABLE_REGISTRY (
    ENTITY_NAME       VARCHAR(255)   NOT NULL,
    DISPLAY_NAME      VARCHAR(255),
    ENABLED           BOOLEAN        DEFAULT TRUE,
    RECORD_COUNT      NUMBER(18, 0),
    LAST_SYNCED       TIMESTAMP_NTZ,
    PROFILE           VARCHAR(255),
    IB_CATALOG        VARCHAR(255)   DEFAULT 'SNOWFLAKEONELAKELAKEHOUSE_CLDB',
    IB_SCHEMA         VARCHAR(255)   DEFAULT 'dbo',
    IB_TABLE          VARCHAR(255),
    IB_RECORD_COUNT   NUMBER(18, 0),
    IB_LAST_SYNCED    TIMESTAMP_NTZ,
    CREATED_AT        TIMESTAMP_NTZ  DEFAULT CURRENT_TIMESTAMP(),
    UPDATED_AT        TIMESTAMP_NTZ  DEFAULT CURRENT_TIMESTAMP(),

    PRIMARY KEY (ENTITY_NAME)
)
COMMENT = 'Registry of FnO entities synced to Iceberg tables via Synapse Link';

-- =============================================================================
-- 004_alter_registry_add_reconciliation_columns.sql
-- Adds cross-platform reconciliation columns to FNOTABLE_REGISTRY.
-- Run as ICEBERG_ADMIN_ROLE (or ACCOUNTADMIN) after 002 has been applied.
-- =============================================================================

USE ROLE accountadmin;
USE DATABASE PRD_EDW_STG;
USE SCHEMA ICEBERG_FNO;

ALTER TABLE IF EXISTS FNOTABLE_REGISTRY ADD COLUMN IF NOT EXISTS FB_RECORD_COUNT NUMBER(18, 0);
ALTER TABLE IF EXISTS FNOTABLE_REGISTRY ADD COLUMN IF NOT EXISTS FB_LAST_RECONCILED TIMESTAMP_NTZ;
ALTER TABLE IF EXISTS FNOTABLE_REGISTRY ADD COLUMN IF NOT EXISTS SL_LAST_RECONCILED TIMESTAMP_NTZ;
ALTER TABLE IF EXISTS FNOTABLE_REGISTRY ADD COLUMN IF NOT EXISTS IB_LAST_RECONCILED TIMESTAMP_NTZ;