-- =============================================================================
-- 001_create_catalog_integration.sql
-- Creates the Iceberg REST Catalog (IRC) integration for Microsoft Fabric
-- OneLake.  This integration enables Snowflake to read Iceberg table metadata
-- from the Fabric Lakehouse via the OneLake Iceberg REST endpoint.
--
-- PREREQUISITES:
--   - Execute 000_deploy_variables.sql first (sets all session variables).
--   - Azure Entra App must have Contributor access on the Fabric Workspace.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE CATALOG INTEGRATION IDENTIFIER($snowflake_fabric_rest_catalog_integration_name)
    CATALOG_SOURCE = ICEBERG_REST
    TABLE_FORMAT   = ICEBERG
    REST_CONFIG = (
        CATALOG_URI  = 'https://onelake.table.fabric.microsoft.com/iceberg'
        CATALOG_NAME = $catalog_name
    )
    REST_AUTHENTICATION = (
        TYPE                 = OAUTH
        OAUTH_TOKEN_URI      = $oauth_token_uri
        OAUTH_CLIENT_ID      = $azure_oauth_app_client_id
        OAUTH_CLIENT_SECRET  = $azure_oauth_client_secret_value
        OAUTH_ALLOWED_SCOPES = ('https://storage.azure.com/.default')
    )
    ENABLED = TRUE;

-- ── Validate ────────────────────────────────────────────────────────────────
SHOW CATALOG INTEGRATIONS LIKE 'SnowflakeOneLakeLakehouse_IRC_INT';
DESC CATALOG INTEGRATION IDENTIFIER($snowflake_fabric_rest_catalog_integration_name);
