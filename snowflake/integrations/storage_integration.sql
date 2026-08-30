USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE STORAGE INTEGRATION AZURE_INTRADAY_STORAGE_INT
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'AZURE'
  ENABLED = TRUE
  AZURE_TENANT_ID = '<% ctx.env.azure_tenant_id %>'
  STORAGE_ALLOWED_LOCATIONS = (
    'azure://<% ctx.env.storage_account %>.blob.core.windows.net/<% ctx.env.landing_container %>/<% ctx.env.landing_path %>'
  );

DESCRIBE INTEGRATION AZURE_INTRADAY_STORAGE_INT;
