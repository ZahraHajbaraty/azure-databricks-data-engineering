from datetime import date
from urllib.parse import parse_qs, urlparse

import pytest

from open_meteo import (
    HOURLY_VARIABLES,
    MAX_BACKFILL_DAYS,
    SITES,
    backfill_days,
    blob_path,
    build_url,
    target_date,
    validate_payload,
)

DAY = date(2026, 11, 29)
SITE = SITES[0]


def _payload(day: date = DAY, hours: int = 24) -> dict:
    hourly = {"time": [f"{day.isoformat()}T{h:02d}:00" for h in range(hours)]}
    for var in HOURLY_VARIABLES:
        hourly[var] = [1.0] * hours
    return {"hourly": hourly}


def test_target_date_is_yesterday_across_month_boundary():
    assert target_date(date(2026, 12, 1)) == date(2026, 11, 30)


def test_build_url_requests_one_utc_day_in_m_per_s():
    query = parse_qs(urlparse(build_url(SITE, DAY)).query)
    assert query["start_date"] == ["2026-11-29"]
    assert query["end_date"] == ["2026-11-29"]
    assert query["timezone"] == ["GMT"]
    assert query["wind_speed_unit"] == ["ms"]
    assert query["hourly"] == [",".join(HOURLY_VARIABLES)]


def test_blob_path_is_partitioned_by_date_and_site():
    assert blob_path(SITE, DAY) == (
        "open_meteo/hourly_wind/date=2026-11-29/site=borssele.json"
    )


def test_site_ids_are_unique():
    ids = [s.site_id for s in SITES]
    assert len(ids) == len(set(ids))


def test_validate_payload_accepts_full_day():
    validate_payload(_payload(), DAY)


@pytest.mark.parametrize(
    "payload, message",
    [
        ({}, "no 'hourly'"),
        (_payload(hours=23), "expected 24"),
        (_payload(day=date(2026, 11, 28)), "not all on"),
    ],
)
def test_validate_payload_rejects_bad_responses(payload, message):
    with pytest.raises(ValueError, match=message):
        validate_payload(payload, DAY)


def test_validate_payload_rejects_missing_variable():
    payload = _payload()
    del payload["hourly"]["wind_speed_100m"]
    with pytest.raises(ValueError, match="missing hourly variables"):
        validate_payload(payload, DAY)


# --- backfill_days ----------------------------------------------------------

TODAY = date(2026, 12, 5)


def test_backfill_days_inclusive_range():
    assert backfill_days(date(2026, 11, 1), date(2026, 11, 3), TODAY) == [
        date(2026, 11, 1),
        date(2026, 11, 2),
        date(2026, 11, 3),
    ]


def test_backfill_days_single_day():
    assert backfill_days(date(2026, 12, 4), date(2026, 12, 4), TODAY) == [
        date(2026, 12, 4)
    ]


def test_backfill_days_allows_max_range():
    days = backfill_days(date(2026, 11, 4), date(2026, 12, 4), TODAY)
    assert len(days) == MAX_BACKFILL_DAYS


@pytest.mark.parametrize(
    "start, end, message",
    [
        (date(2026, 11, 10), date(2026, 11, 1), "is after end"),
        (date(2026, 12, 4), date(2026, 12, 5), "not a complete day"),
        (date(2026, 8, 1), date(2026, 8, 2), "too old"),
        (date(2026, 10, 1), date(2026, 11, 30), "split into ranges"),
    ],
)
def test_backfill_days_rejects_invalid_ranges(start, end, message):
    with pytest.raises(ValueError, match=message):
        backfill_days(start, end, TODAY)
