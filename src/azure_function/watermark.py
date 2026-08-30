import json
import os
from datetime import datetime, timezone

from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient


ACCOUNT_URL = os.environ["STORAGE_ACCOUNT_URL"]
CONTROL_CONTAINER = os.environ["CONTROL_CONTAINER"]

WATERMARK_BLOB = "trade-events/control/intraday_watermark.json"

credential = DefaultAzureCredential()

blob_service = BlobServiceClient(
    account_url=ACCOUNT_URL,
    credential=credential
)


def _blob_client():
    return blob_service.get_blob_client(
        container=CONTROL_CONTAINER,
        blob=WATERMARK_BLOB
    )


def read_watermark() -> datetime:

    client = _blob_client()

    try:
        raw = client.download_blob().readall()

        checkpoint = json.loads(raw)

        return datetime.fromisoformat(
            checkpoint["last_successful_timestamp"]
        )

    except Exception:
        # First-ever run.
        # In real implementation this would be an approved bootstrap value,
        # not an arbitrary historical date.
        bootstrap = os.environ["INITIAL_WATERMARK"]

        return datetime.fromisoformat(bootstrap)


def write_watermark(value: datetime) -> None:

    checkpoint = {
        "last_successful_timestamp": value.isoformat(),
        "updated_at": datetime.now(timezone.utc).isoformat()
    }

    _blob_client().upload_blob(
        json.dumps(checkpoint),
        overwrite=True
    )