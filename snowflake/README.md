# Snowflake folder — Intraday Trading Risk Pipeline

Synthetic/personal implementation. No production credentials, employer code, or proprietary data.

Flow: Source API -> Azure Function -> ADLS -> Event Grid / Storage Queue -> Snowpipe -> RAW -> Stream -> Triggered Task -> SILVER -> Stream -> Triggered Task -> GOLD -> Dynamic Tables -> Power BI.

Intraday outputs are provisional. Authoritative EOD position/P&L is calculated separately in Azure Databricks and synced to Snowflake for serving/reconciliation.

No timestamp watermark is used inside Snowflake. Snowpipe tracks loaded files; Streams maintain downstream CDC offsets.
