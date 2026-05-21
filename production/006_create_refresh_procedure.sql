-- =============================================================================
-- 006_create_refresh_procedure.sql
-- Stored procedure that iterates enabled rows in FNOTABLE_REGISTRY and
-- executes ALTER ICEBERG TABLE ... REFRESH for each one.
-- Returns a JSON array of per-table results.
--
-- MUST be created as ACCOUNTADMIN because externally managed Iceberg tables
-- (OneLake/Fabric) require OWNERSHIP for ALTER ... REFRESH.  EXECUTE AS OWNER
-- means the procedure body runs with ACCOUNTADMIN privileges regardless of
-- the caller's role; ICEBERG_ADMIN_ROLE only needs USAGE on the procedure.
--
-- PREREQUISITES:
--   - Execute 004 and 005 first.
--   - FNOTABLE_REGISTRY must be populated with entity rows.
--
-- Run as: ACCOUNTADMIN
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE DATABASE PRD_EDW_STG;
USE SCHEMA ICEBERG_FNO;

CREATE OR REPLACE PROCEDURE SP_REFRESH_ICEBERG_TABLES()
RETURNS VARIANT
LANGUAGE SQL
EXECUTE AS OWNER
AS
$$
DECLARE
    v_entity_name   VARCHAR;
    v_ib_catalog    VARCHAR;
    v_ib_schema     VARCHAR;
    v_ib_table      VARCHAR;
    v_fqn           VARCHAR;
    v_alter_sql     VARCHAR;
    v_count_sql     VARCHAR;
    v_count         NUMBER;
    v_start_ts      TIMESTAMP_NTZ;
    v_end_ts        TIMESTAMP_NTZ;
    v_duration_sec  FLOAT;
    v_results       ARRAY DEFAULT ARRAY_CONSTRUCT();
    v_status        VARCHAR;
    v_error         VARCHAR;

    cur CURSOR FOR
        SELECT ENTITY_NAME, IB_CATALOG, IB_SCHEMA, IB_TABLE
        FROM PRD_EDW_STG.ICEBERG_FNO.FNOTABLE_REGISTRY
        WHERE ENABLED = TRUE
        ORDER BY ENTITY_NAME;
BEGIN
    FOR rec IN cur DO
        v_entity_name := rec.ENTITY_NAME;
        v_ib_catalog  := rec.IB_CATALOG;
        v_ib_schema   := rec.IB_SCHEMA;
        v_ib_table    := rec.IB_TABLE;
        v_status      := 'success';
        v_error       := NULL;
        v_count       := NULL;

        v_fqn       := v_ib_catalog || '.' || v_ib_schema || '.' || v_ib_table;
        v_alter_sql := 'ALTER ICEBERG TABLE ' || v_fqn || ' REFRESH';
        v_start_ts  := CURRENT_TIMESTAMP()::TIMESTAMP_NTZ;

        BEGIN
            EXECUTE IMMEDIATE :v_alter_sql;

            v_count_sql := 'SELECT COUNT(*) AS CNT FROM ' || v_fqn;
            EXECUTE IMMEDIATE :v_count_sql;
            LET rs RESULTSET := (SELECT CNT FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())));
            LET c CURSOR FOR rs;
            OPEN c;
            FETCH c INTO v_count;
            CLOSE c;

            v_end_ts       := CURRENT_TIMESTAMP()::TIMESTAMP_NTZ;
            v_duration_sec := TIMESTAMPDIFF(MILLISECOND, v_start_ts, v_end_ts) / 1000.0;

            UPDATE PRD_EDW_STG.ICEBERG_FNO.FNOTABLE_REGISTRY
            SET IB_RECORD_COUNT = :v_count,
                IB_LAST_SYNCED  = :v_end_ts,
                UPDATED_AT      = :v_end_ts
            WHERE ENTITY_NAME = :v_entity_name;

        EXCEPTION
            WHEN OTHER THEN
                v_status       := 'failed';
                v_error        := SQLERRM;
                v_end_ts       := CURRENT_TIMESTAMP()::TIMESTAMP_NTZ;
                v_duration_sec := TIMESTAMPDIFF(MILLISECOND, v_start_ts, v_end_ts) / 1000.0;
        END;

        v_results := ARRAY_APPEND(v_results, OBJECT_CONSTRUCT(
            'table',            v_entity_name,
            'fqn',              v_fqn,
            'status',           v_status,
            'error',            v_error,
            'duration_seconds', v_duration_sec,
            'record_count',     v_count
        ));
    END FOR;

    RETURN v_results;
END;
$$;
