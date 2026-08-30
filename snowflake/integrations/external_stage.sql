USE DATABASE <% ctx.env.database %>;
USE SCHEMA RAW;

CREATE OR REPLACE STAGE INTRADAY_TRADES_STAGE
  URL = 'azure://<% ctx.env.storage_account %>.blob.core.windows.net/<% ctx.env.landing_container %>/<% ctx.env.landing_path %>'
  STORAGE_INTEGRATION = AZURE_INTRADAY_STORAGE_INT
  FILE_FORMAT = JSON_FF;

-- LIST @INTRADAY_TRADES_STAGE;
