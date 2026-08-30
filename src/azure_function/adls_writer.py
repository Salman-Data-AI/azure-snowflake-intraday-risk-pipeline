import json
import os
import uuid

from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient


ACCOUNT_URL = os.environ["STORAGE_ACCOUNT_URL"]
LANDING_CONTAINER = os.environ["LANDING_CONTAINER"]

credential = DefaultAzureCredential()

blob_service = BlobServiceClient(
    account_url=ACCOUNT_URL,
    credential=credential
)


def write_raw_payload(
    trades,
    extract_from,
    extract_to
):

    run_id = uuid.uuid4().hex

    date_path = extract_to.strftime("%Y/%m/%d")

    blob_name = (
        f"trade-events/landing/{date_path}/"
        f"trades_{extract_to:%H%M%S}_{run_id}.json"
    )

    payload = {
        "extract_from": extract_from.isoformat(),
        "extract_to": extract_to.isoformat(),
        "run_id": run_id,
        "record_count": len(trades),
        "trades": trades
    }

    client = blob_service.get_blob_client(
        container=LANDING_CONTAINER,
        blob=blob_name
    )

    client.upload_blob(
        json.dumps(payload),
        overwrite=False
    )

    return blob_name
