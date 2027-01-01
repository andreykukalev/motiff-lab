"""A subscription gives Pro on the scan server too, by the Motiff Lab API's word (decision record 0053, section 3)."""

import io
import urllib.error

import pytest
from fastapi.testclient import TestClient

from app.main import create_app
from app.recognise import Reading
from app.subscribers import REMEMBERED_SECONDS, Subscribers
from app.usage import Usage
from tests.test_app import png
from tests.test_auth import token, verifier
from tests.test_merge import page
from tests.test_usage import Api, raises


def says(status: int, body: bytes):
    def down():
        raise urllib.error.HTTPError("https://api.example", status, "", {}, io.BytesIO(body))

    return down


NO_PRO = says(403, b'{"message": "", "code": "pro"}')


def scan(api: Api | None, roles=()):
    usages = Usage(None) if api is None else api.usage
    client = TestClient(create_app(lambda path, number: Reading(page("1", "2")), verify=verifier().verify, other_engines=[], usages=usages))
    return client.post("/recognise", files={"file": ("photo.png", png(), "image/png")}, headers={"Authorization": f"Bearer {token(roles=roles)}"})


def test_a_subscriber_reads_without_the_role_and_it_is_counted():
    api = Api()
    assert scan(api).status_code == 200
    assert list(api.counted.values()) == [1]


@pytest.mark.parametrize(
    "down, status, code",
    [
        (NO_PRO, 403, "pro"),
        (says(503, b'{"message": "", "code": "unavailable"}'), 503, "unavailable"),
        (says(403, b"<html>This web app is stopped"), 503, "unavailable"),
        (says(403, b"[]"), 503, "unavailable"),
        (raises(TimeoutError()), 503, "unavailable"),
    ],
)
def test_who_has_no_subscription_is_refused_and_who_cannot_be_checked_is_told_so(down, status, code):
    api = Api()
    api.down = down
    refused = scan(api)
    assert (refused.status_code, refused.json()["code"]) == (status, code)
    # The role is in the token, so nothing that the API says stops it.
    assert scan(api, roles=["Pro"]).status_code == 200


def test_when_only_the_counter_does_not_answer_a_subscriber_reads():
    api = Api()
    api.down = says(503, b'{"message": "", "code": "usage"}')
    assert scan(api).status_code == 200


def test_where_no_api_is_named_only_the_role_gives_pro():
    assert scan(None).status_code == 403


def test_a_yes_is_remembered_for_minutes_for_the_same_player_and_choice_only():
    api, now = Api(), [1000.0]
    subscribers = Subscribers(api.usage, clock=lambda: now[0])
    assert subscribers.has("player-1", {}) is True
    api.down = NO_PRO
    assert subscribers.has("player-1", {}) is True
    assert subscribers.has("player-2", {}) is False
    assert subscribers.has("player-1", {"Motiff-Plan": "free"}) is False
    now[0] += REMEMBERED_SECONDS
    assert subscribers.has("player-1", {}) is False
    api.down = None
    assert subscribers.has("player-1", {}) is True
