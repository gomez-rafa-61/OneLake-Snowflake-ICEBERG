-- =============================================================================
-- 002_create_external_volume.sql
-- Creates the External Volume pointing to the OneLake Lakehouse storage
-- location, then retrieves the Azure consent URL for granting Snowflake
-- access to the storage account.
--
-- PREREQUISITES:
--   - Execute 000_deploy_variables.sql first.
--   - Execute 001_create_catalog_integration.sql first.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ── Create External Volume ──────────────────────────────────────────────────
EXECUTE IMMEDIATE $$
DECLARE
    constructed_sql VARCHAR;
BEGIN
    SELECT
        'CREATE OR REPLACE EXTERNAL VOLUME IDENTIFIER(''' || $snowflake_fabric_external_volume || ''')' ||
        '\n    STORAGE_LOCATIONS =' ||
        '\n    (' ||
        '\n        (' ||
        '\n            NAME = ''' || $snowflake_fabric_external_volume || ''',' ||
        '\n            STORAGE_PROVIDER = ''AZURE'',' ||
        '\n            STORAGE_BASE_URL = ''' || $storage_base_url || ''',' ||
        '\n            AZURE_TENANT_ID = ''' || $azure_tenant_id || '''' ||
        '\n        )' ||
        '\n    )' ||
        '\n    ALLOW_WRITES = FALSE' ||
        '\n;'
    INTO :constructed_sql;

    EXECUTE IMMEDIATE :constructed_sql;
    RETURN 'External volume created successfully.';
END;
$$;

-- ── Retrieve Azure Consent URL ──────────────────────────────────────────────
-- After running this, click the AZURE_CONSENT_URL to grant Snowflake access.
-- Then add the AZURE_MULTI_TENANT_APP_NAME as a Contributor on the Fabric
-- Workspace via "Manage Access".
DESC EXTERNAL VOLUME IDENTIFIER($snowflake_fabric_external_volume);

SELECT
    PARSE_JSON("property_value")                                                    AS property_value,
    SPLIT_PART(property_value:AZURE_MULTI_TENANT_APP_NAME::STRING, '_', 1)         AS azure_multi_tenant_app_name,
    property_value:AZURE_CONSENT_URL::STRING                                        AS azure_consent_url,
    property_value:AZURE_TENANT_ID::STRING                                          AS azure_tenant_id,
    property_value:STORAGE_PROVIDER::STRING                                          AS storage_provider,
    property_value:STORAGE_REGION::STRING                                            AS storage_region
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE "property" = 'STORAGE_LOCATION_1';
