-- =============================================================================
-- 000_deploy_variables.sql
-- Session variables for the OneLake-Snowflake Iceberg deployment.
--
-- PREREQUISITES:
--   - ACCOUNTADMIN role (or equivalent with CREATE INTEGRATION, CREATE EXTERNAL VOLUME)
--   - Azure Entra App Registration with OAuth client credentials
--   - Fabric Lakehouse URL from Microsoft Fabric portal
--
-- INSTRUCTIONS:
--   1. Replace all <PLACEHOLDER> values with your actual values.
--   2. Execute this script first — all subsequent scripts reference these variables.
--   3. NEVER commit this file with real secrets. Use Snowflake's secret management
--      or inject values at deploy time via CI/CD.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ── Azure OAuth App Credentials ─────────────────────────────────────────────
-- Register an App in Microsoft Entra ID and create a client secret.
SET azure_tenant_id                              = '<YOUR_AZURE_TENANT_ID>';
SET azure_oauth_app_client_id                    = '<YOUR_AZURE_OAUTH_CLIENT_ID>';
SET azure_oauth_client_secret_value              = '<YOUR_AZURE_OAUTH_CLIENT_SECRET>';
SET azure_oauth_app_managed_app_in_local_dir_name = '<YOUR_ENTRA_APP_DISPLAY_NAME>';

-- ── Fabric Lakehouse ────────────────────────────────────────────────────────
-- Copy the Lakehouse URL from the Fabric portal (Properties pane).
SET fabric_lakehouse_name = '<YOUR_FABRIC_LAKEHOUSE_NAME>';
SET fabric_lakehouse_url  = 'azure://onelake.dfs.fabric.microsoft.com/<WORKSPACE_GUID>/<LAKEHOUSE_GUID>';

-- ── Derived Snowflake Object Names (do not edit) ────────────────────────────
SET snowflake_fabric_rest_catalog_integration_name = 'SnowflakeOneLakeLakehouse_IRC_INT';
SET snowflake_fabric_external_volume               = 'SnowflakeOneLakeLakehouse_IRC_EXTERNAL_VOLUME';
SET snowflake_fabric_write_external_volume         = 'SnowflakeOneLakeLakehouse_WRITE_EXTERNAL_VOLUME';
SET snowflake_catalog_linked_db_name               = 'SnowflakeOneLakeLakehouse_CLDB';

-- ── Derived Parameters (computed from above — do not edit) ──────────────────
SET fabric_workspace_id = (
    SELECT REGEXP_SUBSTR(
        $fabric_lakehouse_url,
        'fabric.microsoft.com/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})',
        1, 1, 'e', 1
    )
);

SET fabric_data_item_id = (
    SELECT REGEXP_SUBSTR(
        $fabric_lakehouse_url,
        '/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$',
        1, 1, 'e', 1
    )
);

SET catalog_name    = (SELECT CONCAT_WS('/', $fabric_workspace_id, $fabric_data_item_id));
SET oauth_token_uri = (SELECT CONCAT('https://login.microsoftonline.com/', $azure_tenant_id, '/oauth2/v2.0/token'));
SET storage_base_url = (SELECT CONCAT('azure://onelake.dfs.fabric.microsoft.com/', $catalog_name));

-- ── Validation ──────────────────────────────────────────────────────────────
-- Run this query to inspect all variables before proceeding.
WITH validate_cte AS (
    SELECT 'azure_tenant_id'                                AS variable_name, $azure_tenant_id                              AS variable_value, 'Used in EXTERNAL VOLUME and CATALOG INTEGRATION'               AS notes UNION ALL
    SELECT 'azure_oauth_app_client_id',                      $azure_oauth_app_client_id,                                    'Used in CATALOG INTEGRATION REST_AUTHENTICATION'               UNION ALL
    SELECT 'azure_oauth_client_secret_value',                '********** (redacted)',                                        'Used in CATALOG INTEGRATION REST_AUTHENTICATION'               UNION ALL
    SELECT 'azure_oauth_app_managed_app_in_local_dir_name',  $azure_oauth_app_managed_app_in_local_dir_name,                'Grant Contributor on Fabric Workspace via "Manage Access"'     UNION ALL
    SELECT 'fabric_lakehouse_name',                          $fabric_lakehouse_name,                                         'Reference — used for naming consistency'                        UNION ALL
    SELECT 'fabric_lakehouse_url',                           $fabric_lakehouse_url,                                          'Source URL — workspace GUID / lakehouse GUID'                  UNION ALL
    SELECT 'fabric_workspace_id',                            $fabric_workspace_id,                                           'Extracted from fabric_lakehouse_url'                           UNION ALL
    SELECT 'fabric_data_item_id',                            $fabric_data_item_id,                                           'Extracted from fabric_lakehouse_url'                           UNION ALL
    SELECT 'catalog_name',                                   $catalog_name,                                                  'workspace_id/data_item_id — used in CATALOG INTEGRATION'      UNION ALL
    SELECT 'oauth_token_uri',                                $oauth_token_uri,                                               'Microsoft Entra token endpoint'                               UNION ALL
    SELECT 'storage_base_url',                               $storage_base_url,                                              'OneLake DFS endpoint — used in EXTERNAL VOLUME'               UNION ALL
    SELECT 'snowflake_fabric_rest_catalog_integration_name', $snowflake_fabric_rest_catalog_integration_name,                'Catalog integration object name'                              UNION ALL
    SELECT 'snowflake_fabric_external_volume',               $snowflake_fabric_external_volume,                              'External volume object name'                                  UNION ALL
    SELECT 'snowflake_catalog_linked_db_name',               $snowflake_catalog_linked_db_name,                              'Catalog-linked database name'
)
SELECT * FROM validate_cte;
