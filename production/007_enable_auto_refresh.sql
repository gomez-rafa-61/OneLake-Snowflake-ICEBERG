-- =============================================================================
-- 007_enable_auto_refresh.sql
-- Configures the catalog integration refresh interval and enables AUTO_REFRESH
-- on all unmanaged Iceberg tables in the catalog-linked database.
--
-- PREREQUISITES:
--   - Execute 000–003 first.
--   - Tables must exist in SNOWFLAKEONELAKELAKEHOUSE_CLDB.
--
-- Run as: ACCOUNTADMIN
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- ── Step 1: Set polling interval on catalog integration ─────────────────────
ALTER CATALOG INTEGRATION SNOWFLAKEONELAKELAKEHOUSE_IRC_INT
    SET REFRESH_INTERVAL_SECONDS = 60;

-- ── Step 2: Enable AUTO_REFRESH on all unmanaged Iceberg tables ─────────────
CREATE OR REPLACE PROCEDURE SP_ENABLE_AUTO_REFRESH_ALL_ICEBERG_TABLES(
    p_database VARCHAR DEFAULT 'SNOWFLAKEONELAKELAKEHOUSE_CLDB'
)
RETURNS STRING
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
DECLARE
    table_cursor CURSOR FOR
        SELECT "database_name", "schema_name", "name"
        FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
        WHERE "iceberg_table_type" = 'UNMANAGED';
    db_name     STRING;
    schema_name STRING;
    table_name  STRING;
    alter_sql   STRING;
    counter     INTEGER DEFAULT 0;
BEGIN
    EXECUTE IMMEDIATE 'SHOW ICEBERG TABLES IN DATABASE ' || p_database;

    OPEN table_cursor;
    FOR record IN table_cursor DO
        db_name     := record."database_name";
        schema_name := record."schema_name";
        table_name  := record."name";
        alter_sql   := 'ALTER ICEBERG TABLE ' || db_name || '.' || schema_name || '.' || table_name || ' SET AUTO_REFRESH = TRUE';
        EXECUTE IMMEDIATE alter_sql;
        counter := counter + 1;
    END FOR;
    CLOSE table_cursor;

    RETURN 'Successfully enabled AUTO_REFRESH on ' || counter || ' tables';
END;
$$;

CALL SP_ENABLE_AUTO_REFRESH_ALL_ICEBERG_TABLES('SNOWFLAKEONELAKELAKEHOUSE_CLDB');

-- ── Step 3: Verify ──────────────────────────────────────────────────────────
SHOW ICEBERG TABLES IN DATABASE SNOWFLAKEONELAKELAKEHOUSE_CLDB;

SELECT "name", "schema_name", "auto_refresh_status"
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
ORDER BY "name";
