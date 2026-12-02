"""Azure Function: daily Open-Meteo wind data -> lake/bronze (raw JSON)."""

from __future__ import annotations

import json
import logging
import os
from datetime import date, datetime, timezone

import azure.functions as func
import requests
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient, ContentSettings

from open_meteo import SITES, blob_path, build_url, target_date, validate_payload

app = func.FunctionApp()


def _container_client():
    # DefaultAzureCredential uses the user-assigned managed identity named in
    # the AZURE_CLIENT_ID app setting. No keys or connection strings.
    service = BlobServiceClient(
        account_url=os.environ["LAKE_ACCOUNT_URL"],
        credential=DefaultAzureCredential(),
    )
    return service.get_container_client(os.environ.get("LAKE_CONTAINER", "bronze"))


def ingest_day(day: date) -> int:
    container = _container_client()
    ingested_at = datetime.now(timezone.utc).isoformat()

    for site in SITES:
        url = build_url(site, day)
        response = requests.get(url, timeout=30)
        response.raise_for_status()
        payload = response.json()
        validate_payload(payload, day)

        path = blob_path(site, day)
        container.upload_blob(
            name=path,
            data=json.dumps(payload),
            overwrite=True,  # re-running a day replaces the file
            content_settings=ContentSettings(content_type="application/json"),
            # Lineage on the raw file itself; the payload stays untouched.
            metadata={
                "source": "open-meteo",
                "site_id": site.site_id,
                "data_date": day.isoformat(),
                "ingested_at_utc": ingested_at,
            },
        )
        logging.info("Wrote %s", path)

    return len(SITES)


# Every day at 06:00 UTC (NCRONTAB: sec min hour day month weekday).
@app.timer_trigger(schedule="0 0 6 * * *", arg_name="timer", run_on_startup=False)
def ingest_open_meteo(timer: func.TimerRequest) -> None:
    day = target_date(datetime.now(timezone.utc).date())
    count = ingest_day(day)
    logging.info("Open-Meteo ingestion done: %d sites for %s", count, day)
