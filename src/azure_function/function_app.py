import logging
import os
from datetime import datetime, timezone, timedelta

import azure.functions as func

from api_client import fetch_trades
from watermark import read_watermark, write_watermark
from adls_writer import write_raw_payload


app = func.FunctionApp()


@app.timer_trigger(
    schedule="%TRADE_POLL_SCHEDULE%",
    arg_name="timer",
    run_on_startup=False
)
def ingest_intraday_trades(timer: func.TimerRequest) -> None:

    logging.info("Intraday trade ingestion started")

    # 1. Read last successful extraction point
    watermark = read_watermark()

    # Small intentional overlap to protect against boundary/late-commit issues
    extract_from = watermark - timedelta(minutes=1)

    # Freeze the upper boundary for THIS extraction run
    extract_to = datetime.now(timezone.utc)

    logging.info(
        "Extracting trades from %s to %s",
        extract_from.isoformat(),
        extract_to.isoformat()
    )

    # 2. Call source API, handling pagination inside fetch_trades()
    trades = fetch_trades(
        modified_from=extract_from,
        modified_to=extract_to
    )

    if not trades:
        logging.info("No new trades returned")

        # Only do this if the source API guarantees the queried
        # time interval is complete.
        write_watermark(extract_to)

        return

    # 3. Persist raw API response BEFORE moving the watermark
    blob_path = write_raw_payload(
        trades=trades,
        extract_from=extract_from,
        extract_to=extract_to
    )

    logging.info("Raw payload written to %s", blob_path)

    # 4. Advance checkpoint only after durable landing succeeds
    write_watermark(extract_to)

    logging.info(
        "Watermark advanced to %s",
        extract_to.isoformat()
    )