!source 00_setup.sql;

!source security/roles.sql;
USE ROLE ACCOUNTADMIN;

!source integrations/file_format.sql;
!source integrations/storage_integration.sql;
!source integrations/notification_integration.sql;
!source integrations/external_stage.sql;

!source ddl/bronze_tables.sql;
!source integrations/snowpipe.sql;

!source ddl/silver_tables.sql;
!source ddl/gold_tables.sql;
!source ddl/history_tables.sql;
!source ddl/reconciliation_tables.sql;

!source streams/bronze_to_silver_stream.sql;
!source streams/silver_to_gold_stream.sql;

!source procedures/load_silver.sql;
!source procedures/load_gold.sql;
!source procedures/reconcile_intraday_vs_eod.sql;

!source tasks/silver_triggered_task.sql;
!source tasks/gold_triggered_task.sql;

!source dynamic_tables/dt_vwap.sql;
!source dynamic_tables/dt_intraday_position_delta.sql;
!source dynamic_tables/dt_intraday_pnl.sql;

!source views/vw_intraday_dashboard.sql;
!source views/vw_reconciliation_status.sql;

!source security/grants.sql;
GRANT SELECT ON ALL DYNAMIC TABLES IN SCHEMA INTRADAY_RISK.SILVER TO ROLE RISK_PIPELINE_ROLE;
