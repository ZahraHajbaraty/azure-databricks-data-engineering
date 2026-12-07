"""Azure Functions: Open-Meteo wind data -> lake/bronze (raw JSON).

- ingest_open_meteo:   timer, every day, loads yesterday.
- backfill_open_meteo: HTTP (function key), loads a date range on demand.

Both use the same ingest_day(), so backfilled and daily files are identical.
"""

from __future__ import annotations

import json
import logging
import os
from datetime import date, datetime, timezone

import azure.functions as func
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient, ContainerClient, ContentSettings

from http_session import build_session
from open_meteo import (
    SITES,
    backfill_days,
    blob_path,
    build_url,
    target_date,
    validate_payload,
)

app = func.FunctionApp()


def _container_client() -> ContainerClient:
    # DefaultAzureCredential uses the user-assigned managed identity named in
    # the AZURE_CLIENT_ID app setting. No keys or connection strings.
    service = BlobServiceClient(
        account_url=os.environ["LAKE_ACCOUNT_URL"],
        credential=DefaultAzureCredential(),
    )
    return service.get_container_client(os.environ.get("LAKE_CONTAINER", "bronze"))


def ingest_day(day: date, container: ContainerClient | None = None) -> int:
    """Load all sites for one day. Every site is attempted, even if an earlier
    one fails; the run fails at the end if any site failed."""
    container = container or _container_client()
    session = build_session()  # retries 429/5xx with backoff
    ingested_at = datetime.now(timezone.utc).isoformat()
    failed: dict[str, str] = {}

    for site in SITES:
        try:
            response = session.get(build_url(site, day), timeout=30)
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
        except Exception as error:  # noqa: BLE001 - try the other sites first
            logging.exception("Failed %s for %s", site.site_id, day)
            failed[site.site_id] = str(error)

    if failed:
        # Fail the invocation so it shows as an error in monitoring.
        raise RuntimeError(
            f"{len(failed)} of {len(SITES)} sites failed for {day}: {sorted(failed)}"
        )
    return len(SITES)


# Every day at 06:30 UTC (NCRONTAB: sec min hour day month weekday).
@app.timer_trigger(schedule="0 30 6 * * *", arg_name="timer", run_on_startup=False)
def ingest_open_meteo(timer: func.TimerRequest) -> None:
    day = target_date(datetime.now(timezone.utc).date())
    count = ingest_day(day)
    logging.info("Open-Meteo ingestion done: %d sites for %s", count, day)


def _json(body: dict, status: int) -> func.HttpResponse:
    return func.HttpResponse(
        json.dumps(body), status_code=status, mimetype="application/json"
    )


# POST /api/backfill?start=YYYY-MM-DD&end=YYYY-MM-DD   (needs a function key)
@app.route(route="backfill", methods=["POST"], auth_level=func.AuthLevel.FUNCTION)
def backfill_open_meteo(req: func.HttpRequest) -> func.HttpResponse:
    try:
        start = date.fromisoformat(req.params["start"])
        end = date.fromisoformat(req.params["end"])
        days = backfill_days(start, end, datetime.now(timezone.utc).date())
    except KeyError as missing:
        return _json({"error": f"missing query parameter {missing}"}, 400)
    except ValueError as invalid:
        return _json({"error": str(invalid)}, 400)

    logging.info("Backfill requested: %s to %s (%d days)", start, end, len(days))
    container = _container_client()
    loaded: list[str] = []
    failed: dict[str, str] = {}

    # Keep going when one day fails; loads are idempotent, so re-running the
    # same range later only redoes what is needed.
    for day in days:
        try:
            ingest_day(day, container)
            loaded.append(day.isoformat())
        except Exception as error:  # noqa: BLE001 - report per day, then continue
            logging.exception("Backfill failed for %s", day)
            failed[day.isoformat()] = str(error)

    logging.info(
        "Backfill done: %d days loaded, %d failed (%s to %s)",
        len(loaded),
        len(failed),
        start,
        end,
    )
    body = {
        "start": start.isoformat(),
        "end": end.isoformat(),
        "days_loaded": len(loaded),
        "files_written": len(loaded) * len(SITES),
        "failed": failed,
    }
    return _json(body, 502 if failed else 200)
