USE DATABASE INTRADAY_RISK;

-- Version history for trades.
-- SILVER.TRADES keeps only the latest version of each trade. Bronze is append-only,
-- so every landed version can be rebuilt from it here. No extra stream, task or
-- procedure is needed.
--
-- The one-minute extraction overlap can land the same trade version twice.
-- Exact repeats are removed; real amendments are kept.
-- The validity filters match SILVER.LOAD_TRADES_FROM_BRONZE. Keep them in step.
-- History reaches back only as far as RAW.TRADES_BRONZE is retained.
CREATE OR REPLACE DYNAMIC TABLE SILVER.TRADES_HISTORY
  TARGET_LAG = '1 hour'
  WAREHOUSE = WH_INTRADAY_RISK
AS
WITH LANDED AS (
    SELECT
        F.VALUE:tradeId::STRING AS TRADE_ID,
        TRY_TO_TIMESTAMP_NTZ(COALESCE(
            F.VALUE:sourceModifiedTs::STRING,
            F.VALUE:tradeTimestamp::STRING
        )) AS SOURCE_MODIFIED_TS,
        TRY_TO_TIMESTAMP_NTZ(F.VALUE:tradeTimestamp::STRING) AS TRADE_TS,
        F.VALUE:bookId::STRING AS BOOK_ID,
        F.VALUE:traderId::STRING AS TRADER_ID,
        F.VALUE:productCode::STRING AS PRODUCT_CODE,
        UPPER(F.VALUE:side::STRING) AS SIDE,
        TRY_TO_DECIMAL(F.VALUE:quantity::STRING, 18, 4) AS QUANTITY,
        TRY_TO_DECIMAL(F.VALUE:executionPrice::STRING, 18, 6) AS EXECUTION_PRICE,
        F.VALUE:currency::STRING AS CURRENCY,
        B.RAW_PAYLOAD:run_id::STRING AS SOURCE_RUN_ID,
        B.SOURCE_FILE,
        B.LOAD_TS AS BRONZE_LOAD_TS
    FROM RAW.TRADES_BRONZE B,
         LATERAL FLATTEN(INPUT => B.RAW_PAYLOAD:trades) F
    WHERE F.VALUE:tradeId IS NOT NULL
      AND F.VALUE:tradeTimestamp IS NOT NULL
      AND F.VALUE:bookId IS NOT NULL
      AND F.VALUE:productCode IS NOT NULL
      AND UPPER(F.VALUE:side::STRING) IN ('BUY','SELL')
      AND TRY_TO_DECIMAL(F.VALUE:quantity::STRING, 18, 4) > 0
      AND TRY_TO_DECIMAL(F.VALUE:executionPrice::STRING, 18, 6) IS NOT NULL
),
VERSIONS AS (
    -- Keep the first landing of each distinct version.
    SELECT *
    FROM LANDED
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY TRADE_ID, SOURCE_MODIFIED_TS, TRADE_TS, BOOK_ID, TRADER_ID,
                     PRODUCT_CODE, SIDE, QUANTITY, EXECUTION_PRICE, CURRENCY
        ORDER BY BRONZE_LOAD_TS, SOURCE_FILE
    ) = 1
)
SELECT
    TRADE_ID,
    ROW_NUMBER() OVER (
        PARTITION BY TRADE_ID
        ORDER BY SOURCE_MODIFIED_TS NULLS FIRST, BRONZE_LOAD_TS, SOURCE_FILE
    ) AS VERSION_NO,
    SOURCE_MODIFIED_TS AS VALID_FROM_TS,
    LEAD(SOURCE_MODIFIED_TS) OVER (
        PARTITION BY TRADE_ID
        ORDER BY SOURCE_MODIFIED_TS NULLS FIRST, BRONZE_LOAD_TS, SOURCE_FILE
    ) AS VALID_TO_TS,
    ROW_NUMBER() OVER (
        PARTITION BY TRADE_ID
        ORDER BY SOURCE_MODIFIED_TS DESC NULLS LAST, BRONZE_LOAD_TS DESC, SOURCE_FILE DESC
    ) = 1 AS IS_CURRENT,
    TRADE_TS,
    BOOK_ID,
    TRADER_ID,
    PRODUCT_CODE,
    SIDE,
    QUANTITY,
    EXECUTION_PRICE,
    CURRENCY,
    SOURCE_RUN_ID,
    SOURCE_FILE,
    BRONZE_LOAD_TS
FROM VERSIONS;
