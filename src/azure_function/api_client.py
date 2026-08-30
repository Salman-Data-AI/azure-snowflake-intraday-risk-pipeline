import os
import requests

from azure.identity import DefaultAzureCredential


API_URL = os.environ["TRADE_API_URL"]
API_SCOPE = os.environ["TRADE_API_SCOPE"]

credential = DefaultAzureCredential()


def _auth_header():

    token = credential.get_token(API_SCOPE)

    return {
        "Authorization": f"Bearer {token.token}",
        "Accept": "application/json"
    }


def fetch_trades(modified_from, modified_to):

    all_trades = []
    next_page = None

    while True:

        params = {
            "modifiedFrom": modified_from.isoformat(),
            "modifiedTo": modified_to.isoformat(),
            "pageSize": 1000
        }

        if next_page:
            params["pageToken"] = next_page

        response = requests.get(
            API_URL,
            headers=_auth_header(),
            params=params,
            timeout=30
        )

        response.raise_for_status()

        payload = response.json()

        all_trades.extend(
            payload.get("trades", [])
        )

        next_page = payload.get("nextPageToken")

        if not next_page:
            break

    return all_trades
