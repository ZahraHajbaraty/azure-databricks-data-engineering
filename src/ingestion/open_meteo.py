"""Pure logic for the Open-Meteo ingestion (no Azure dependencies, unit-tested)."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, timedelta
from urllib.parse import urlencode

API_URL = "https://api.open-meteo.com/v1/forecast"

HOURLY_VARIABLES = (
    "wind_speed_100m",
    "wind_direction_100m",
    "wind_gusts_10m",
    "temperature_2m",
)


@dataclass(frozen=True)
class Site:
    """A Dutch offshore wind farm location (approximate centre)."""

    site_id: str
    name: str
    latitude: float
    longitude: float


SITES: tuple[Site, ...] = (
    Site("borssele", "Borssele", 51.70, 3.00),
    Site("hollandse_kust_zuid", "Hollandse Kust Zuid", 52.31, 4.03),
    Site("hollandse_kust_noord", "Hollandse Kust Noord", 52.71, 4.25),
    Site("gemini", "Gemini", 54.04, 5.96),
)


def target_date(today: date) -> date:
    """The run loads the last complete UTC day: yesterday."""
    return today - timedelta(days=1)


def build_url(site: Site, day: date) -> str:
    """Open-Meteo request for one site and one full UTC day, wind in m/s."""
    params = {
        "latitude": site.latitude,
        "longitude": site.longitude,
        "hourly": ",".join(HOURLY_VARIABLES),
        "start_date": day.isoformat(),
        "end_date": day.isoformat(),
        "timezone": "GMT",
        "wind_speed_unit": "ms",
    }
    return f"{API_URL}?{urlencode(params)}"


def blob_path(site: Site, day: date) -> str:
    """Hive-style partitioned path in the bronze container.

    One file per site per day, so a re-run overwrites instead of duplicating
    (idempotent loads).
    """
    return f"open_meteo/hourly_wind/date={day.isoformat()}/site={site.site_id}.json"


def validate_payload(payload: dict, day: date) -> None:
    """Fail loudly on an unexpected response instead of landing bad data."""
    hourly = payload.get("hourly")
    if not isinstance(hourly, dict):
        raise ValueError("response has no 'hourly' object")

    times = hourly.get("time", [])
    if len(times) != 24:
        raise ValueError(f"expected 24 hourly values, got {len(times)}")
    if not all(t.startswith(day.isoformat()) for t in times):
        raise ValueError(f"hourly times are not all on {day.isoformat()}")

    missing = [v for v in HOURLY_VARIABLES if v not in hourly]
    if missing:
        raise ValueError(f"missing hourly variables: {missing}")
