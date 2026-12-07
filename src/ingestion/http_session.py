"""HTTP session with automatic retries for the Open-Meteo API.

A free public API sometimes answers 503 (busy) or 429 (too many requests),
especially at the start of an hour when many scheduled jobs call it. Those
errors are temporary, so retry with exponential backoff instead of failing.
"""

from __future__ import annotations

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

# Temporary errors worth retrying. 4xx errors such as 400 (bad request) are
# NOT retried: they mean our request is wrong and a retry gives the same.
RETRY_STATUS_CODES = (429, 500, 502, 503, 504)


def build_retry() -> Retry:
    # Waits ~2, 4, 8, 16 s between the 4 retries (max ~30 s in total),
    # or what the server asks for in a Retry-After header.
    return Retry(
        total=4,
        backoff_factor=2,
        status_forcelist=RETRY_STATUS_CODES,
        allowed_methods=frozenset({"GET"}),
        respect_retry_after_header=True,
        raise_on_status=False,  # after the last retry, return the response;
        # raise_for_status() in the caller then raises a clear HTTPError
    )


def build_session() -> requests.Session:
    session = requests.Session()
    session.mount("https://", HTTPAdapter(max_retries=build_retry()))
    return session
