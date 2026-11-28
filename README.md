# Azure–Snowflake Intraday Risk Pipeline

> Event-driven trade ingestion, incremental risk analytics, and authoritative end-of-day reconciliation.

![Azure](https://img.shields.io/badge/Microsoft_Azure-0078D4?logo=microsoftazure&logoColor=white) ![Snowflake](https://img.shields.io/badge/Snowflake-29B5E8?logo=snowflake&logoColor=white) ![Databricks](https://img.shields.io/badge/Databricks-FF3621?logo=databricks&logoColor=white) ![Python](https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white) ![SQL](https://img.shields.io/badge/SQL-336791) ![Power BI](https://img.shields.io/badge/Power_BI-F2C811)

## Overview

A reference implementation of a hybrid cloud data architecture for commodity trading and risk analytics. It combines incremental trade capture on Azure with event-driven processing in Snowflake to deliver timely visibility into trading activity, position changes and indicative profit and loss (P&L).

The design separates the **intraday speed path** from the **authoritative end-of-day (EOD) batch path**, balancing analytical freshness with financial accuracy, reconciliation and operational control.

This repository contains synthetic, personal sample code. It does not contain employer code, production credentials or proprietary trading data.

## Business problem

Trading and risk teams need visibility into execution activity and changing exposures throughout the trading day, without waiting for the official EOD calculation. Repeated full extracts and batch recomputation can increase latency and compute costs. Conversely, intraday estimates alone cannot substitute for authoritative positions or official P&L.

The architecture addresses these competing needs with incremental ingestion, change-driven transformations, provisional risk metrics and EOD reconciliation.

## Architecture

![Architecture diagram](docs/architecture-diagram.png)

See the [architecture write-up](docs/architecture-writeup.txt) for the detailed processing flow.

### 1. Intraday speed path

```mermaid
flowchart TD
    A[Trading / ETRM platform] --> B[Incremental Trade API]
    B --> C[Timer-triggered Azure Function]
    C <--> W[Azure Storage checkpoint]
    C --> D[ADLS Gen2: raw JSON]
    D --> E[Azure Event Grid]
    E --> F[Azure Storage Queue]
    F --> G[Snowflake notification integration]
    G --> H[Snowpipe auto-ingest]
    D -. External stage .-> H
    H --> I[Bronze: RAW / VARIANT]
    I --> J[Append-only Stream]
    J --> K[Triggered Task + MERGE]
    K --> L[Silver: validated trades]
    L --> M[Standard Stream]
    M --> N[Triggered Task + MERGE]
    N --> O[Gold: intraday trade activity]
    P[Product master] --> N
    O --> Q[Dynamic Tables]
    X[Market prices] --> Q
    Q --> R[Serving views]
    R --> S[Power BI]
```

- **Extraction:** A configurable timer-triggered Azure Function retrieves new and modified trades through a paginated API using Azure identity credentials. The intended schedule is restricted to the configured trading window.
- **Checkpointing:** A persisted watermark, frozen extraction upper bound and one-minute overlap reduce boundary-related data loss. The checkpoint advances after successful raw landing; empty intervals advance only under the documented source-completeness assumption.
- **Durable landing:** Date-partitioned JSON files retain the extraction window, run ID, record count and trade payload for traceability and replay.
- **Event-driven ingestion:** Event Grid and Azure Storage Queue notify Snowpipe through a Snowflake notification integration. An external stage and storage integration provide access to the raw files.
- **Incremental transformations:** Streams and triggered Tasks process changes using SQL stored procedures and business-key MERGE operations.
- **Serving:** Dynamic Tables target five-minute freshness, exposing intraday metrics through analytical views.

### 2. Authoritative EOD batch path

```mermaid
flowchart TD
    A[ZEMA market data / EOD trades] --> D[Azure Databricks]
    B[Inventory / production / actuals] --> D
    C[Freeze files / reference data / adjustments] --> D
    D --> E[Bronze / Silver / Gold]
    E --> F[Canonical trading models]
    F --> G[Official P&L data product]
    F --> H[Official position data product]
    G --> I[EOD controls and reconciliation]
    H --> I
    I --> J[Publish to Snowflake]
    J --> K[Power BI / downstream consumers]
    L[Intraday trade activity] --> M[Intraday vs EOD reconciliation]
    J --> M
    M --> N[Reconciliation status view]
```

The EOD path incorporates broader business inputs and produces authoritative positions and P&L. Snowflake acts as the common serving layer. The Databricks implementation and EOD publishing integration are architectural scope, not fully implemented in this repository.

## Data model

| Layer | Objects | Responsibility |
|---|---|---|
| RAW / Bronze | `TRADES_BRONZE` | Raw payload landing in VARIANT, file lineage and load timestamp |
| Silver | `TRADES`, `MARKET_PRICES`, `OPENING_POSITIONS` | Typed trades, validation, deduplication and supporting reference inputs |
| Gold | `INTRADAY_TRADE_ACTIVITY`, `EOD_TRADE_SUMMARY` | Signed quantities, contract multipliers, notionals and official EOD summary |
| Control | `PRODUCT_MASTER`, `INTRADAY_EOD_RECON` | Product attributes and reconciliation results |
| Serving | Dynamic Tables and views | Consumer-facing risk analytics and reconciliation status |

## Risk analytics

| Metric | Calculation / purpose |
|---|---|
| Five-minute VWAP | Sum of execution price × quantity divided by total quantity within each five-minute bucket |
| Intraday position delta | Buy quantity minus sell quantity, aggregated by business date, book and product |
| Signed trade notional | Signed quantity × execution price × contract multiplier |
| Indicative trading P&L delta | Net intraday quantity × latest market price × contract multiplier minus signed executed notional |
| EOD reconciliation | Compare intraday and official EOD trade counts and net quantities by business date, book and product; flag MATCH or EXCEPTION |

The position delta is **not** the complete official position, and indicative trading P&L is **not** official portfolio P&L. Market-price currency alignment and other valuation conventions must be addressed before production use.

## Engineering design decisions

| Concern | Approach |
|---|---|
| Incremental extraction | Source modification-time watermark with overlap and pagination |
| Replayability | Durable raw JSON landing and source-file lineage |
| Duplicate handling | Snowpipe file-load tracking plus trade-ID deduplication and MERGE |
| Out-of-order updates | Source modification timestamps guard Silver updates against older versions |
| Change data capture | Append-only Bronze Stream and standard Silver Stream |
| Orchestration | Triggered Tasks using `SYSTEM$STREAM_HAS_DATA` |
| Cost efficiency | Change-driven processing, X-Small warehouse, auto-resume and 60-second auto-suspend |
| Freshness | Dynamic Tables configured with a five-minute target lag (not a guaranteed end-to-end SLA) |
| Access control | Separate pipeline, analyst and administrator roles |
| Observability | Copy history, stream change availability, layer freshness, task history and credit metering |
| Financial control | Separate provisional and authoritative paths with EOD reconciliation |

## Technology stack

- **Azure:** Azure Functions, Azure Identity, ADLS Gen2, Event Grid, Azure Storage Queue.
- **Snowflake:** Snowpipe, storage and notification integrations, external stages, VARIANT, Streams, triggered Tasks, SQL stored procedures, Dynamic Tables, RBAC and ACCOUNT_USAGE.
- **Databricks:** Medallion architecture and canonical EOD trading products (design scope).
- **Languages and consumption:** Python, SQL, JSON, YAML and Power BI (intended dashboard consumer).

## Repository structure

```text
.
├── docs/
│   ├── architecture-diagram.png
│   └── architecture-writeup.txt
├── src/
│   └── azure_function/
│       ├── function_app.py
│       ├── api_client.py
│       ├── adls_writer.py
│       ├── watermark.py
│       └── sample_trade.txt
├── snowflake/
│   ├── 00_setup.sql
│   ├── deploy_all.sql
│   ├── README.md
│   ├── ddl/
│   ├── integrations/
│   ├── streams/
│   ├── procedures/
│   ├── tasks/
│   ├── dynamic_tables/
│   ├── views/
│   ├── security/
│   └── monitoring/
├── snowflake.yml
└── README.md
```

## Setup and deployment

This is a reference implementation, not a turnkey deployment package.

1. Provision an Azure Function App, storage account, landing and control containers, Event Grid subscription and Storage Queue. Configure identity permissions and the source API.
2. Install the Python dependencies: `azure-functions`, `azure-identity`, `azure-storage-blob` and `requests`.
3. Configure Function App environment variables:

   | Variable | Purpose |
   |---|---|
   | `TRADE_POLL_SCHEDULE` | Timer schedule |
   | `TRADE_API_URL` | Incremental API endpoint |
   | `TRADE_API_SCOPE` | Azure identity token scope |
   | `STORAGE_ACCOUNT_URL` | Azure Blob endpoint |
   | `LANDING_CONTAINER` | Raw payload container |
   | `CONTROL_CONTAINER` | Checkpoint container |
   | `INITIAL_WATERMARK` | Approved bootstrap timestamp |

4. Populate environment-specific placeholders in `snowflake.yml` and render the templated integration SQL. Configure Azure consent and storage/queue permissions for the Snowflake integrations.
5. Review `snowflake/deploy_all.sql` as the intended deployment order. The script references a history-table DDL file not currently included; resolve that reference before execution. Validate role privileges, integration settings and task activation.
6. Supply compatible trade payloads, product reference data, market prices and EOD summaries. Verify ingestion, transformations, serving views and reconciliation before connecting a BI consumer.

See [Snowflake implementation notes](snowflake/README.md).

## Observability and operations

The [monitoring scripts](snowflake/monitoring/) cover:

- Snowpipe copy history and ingestion activity.
- Stream change availability and latest Bronze, Silver and Gold timestamps.
- Triggered Task execution states, failures and query IDs.
- Warehouse, Snowpipe and service-level credit consumption.

The reconciliation procedure compares counts and net quantities and records exceptions for investigation; it does not currently reconcile P&L amounts.

## Scope and production hardening

The sample demonstrates the Azure ingestion and Snowflake transformation/serving patterns. Before production deployment, additional work would include:

- API retries, explicit checkpoint-not-found handling, concurrency protection and trading-calendar validation.
- Schema-contract alignment between the illustrative sample message and the normalized ingestion payload, plus quarantine of invalid records.
- Explicit cancellation/deletion handling, automated tests and replay validation.
- Market-data ingestion, currency conversion and comprehensive position/P&L valuation.
- Databricks EOD processing and publishing implementation, automated reconciliation scheduling and Power BI report development.
- Infrastructure as code, CI/CD, alerting and end-to-end latency benchmarking.

## Key takeaway

The project demonstrates how a low-latency, event-driven trading analytics pipeline can coexist with an authoritative batch calculation architecture. It emphasizes incremental processing, traceability, cost-aware compute and a clear distinction between actionable intraday estimates and official financial results.
