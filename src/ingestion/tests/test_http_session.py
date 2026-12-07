from http_session import build_retry, build_session


def test_retries_temporary_server_errors():
    retry = build_retry()
    for status in (429, 500, 502, 503, 504):
        assert retry.is_retry("GET", status_code=status)


def test_does_not_retry_client_errors():
    retry = build_retry()
    for status in (400, 401, 403, 404):
        assert not retry.is_retry("GET", status_code=status)


def test_retry_budget_is_bounded():
    retry = build_retry()
    assert retry.total == 4
    assert retry.backoff_factor == 2


def test_session_uses_retry_for_https():
    adapter = build_session().get_adapter("https://api.open-meteo.com")
    assert adapter.max_retries.total == 4
    assert 503 in adapter.max_retries.status_forcelist
