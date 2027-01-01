"""What a Pro player has left of the month (decision record 0053): asked of the Motiff Lab API before a page or a recording is
read, and told to it after. The API is asked with the player's own token, which auth.py has just checked and which is for that
API; nothing of the player's is kept here. What was read is named so that the player cannot name it first with an amount of their
own (Usage.receipt). Where USAGE_API is not set, as on the player's own computer, nothing is counted,
and neither is the probe. When the API does not answer, the music is read all the same and the log says so.
"""

from __future__ import annotations

import hashlib
import hmac
import http.client
import json
import logging
import os
import secrets
import threading
import urllib.error
import urllib.parse
import urllib.request
from collections.abc import Callable, Mapping
from typing import Any, NamedTuple

from app import auth, job_store

PAGES = "pages"
SECONDS = "recordingSeconds"

# What a recording's part has in common with its neighbours, so that the seams are heard on both sides: the app says how
# many seconds, and they are not counted twice. More than this is not taken from it.
OVERLAP_HEADER = "Motiff-Overlap"
MOST_OVERLAP = 10.0

# A little more than the API itself waits for its database: 5 seconds for the plan and 5 for the counter.
TIMEOUT_SECONDS = 12

# The key of the receipts, beside the engines' figures and not among the jobs, which are deleted after a day.
KEY_NAME = "usage/key"

# URLError, HTTPError and a timeout are OSErrors; the rest are an answer cut off, of another shape or a wrong address.
NO_ANSWER = (OSError, http.client.HTTPException, ValueError, KeyError, TypeError)

_log = logging.getLogger("uvicorn.error")


def _log_silence(error: Exception) -> None:
    _log.warning("The usage API did not answer: %s.", type(error).__name__)


def _send(request: urllib.request.Request) -> Any:
    with urllib.request.urlopen(request, timeout=TIMEOUT_SECONDS) as response:  # noqa: S310 (an https URL from configuration)
        return json.load(response)


def _code(error: urllib.error.HTTPError) -> str:
    """The code of the API's refusal; empty when it is not the API's, as of a host with no API on it."""
    try:
        return str(json.load(error)["code"])
    except NO_ANSWER:
        return ""


class Standing(NamedTuple):
    """What the API answers: what is left of a counter, when the month renews, and whether it has counted the receipt."""

    left: int
    renews: str
    counted: bool


class Month:
    """The month of the player whose request has these headers; without a base nothing is counted."""

    def __init__(self, base: str | None, headers: Mapping[str, str], send: Callable[[urllib.request.Request], Any]) -> None:
        self._base = base
        self._headers = headers
        self._send = send

    def refusal(self, counter: str, needed: int = 1, receipt: str | None = None) -> dict[str, Any] | None:
        """Why `needed` more may not be read, with what is left and when the month renews; None when it may. What the month
        has counted under `receipt` already may be had again."""
        query = f"?receipt={urllib.parse.quote(receipt)}" if receipt else ""
        now = self._ask(counter + query)
        if now is None or now.counted or now.left >= needed:
            return None
        return {"message": "This is more than is left of the month's Pro.", "code": "limit", "counter": counter, "left": now.left, "renews": now.renews}

    def take(self, counter: str, amount: int, receipt: str) -> None:
        self._ask(counter, {"amount": amount, "receipt": receipt})

    def is_pro(self) -> bool | None:
        """Whether the player has Pro, which the API checks before it answers of any counter; None when it does not answer."""
        if self._base is None:
            return False
        try:
            return self._answer(PAGES) is not None
        except urllib.error.HTTPError as error:
            _log_silence(error)
            # "usage": only the counter does not answer, which is asked after the plan.
            return {"pro": False, "usage": True}.get(_code(error))
        except NO_ANSWER as error:
            _log_silence(error)
            return None

    def _ask(self, path: str, body: dict[str, Any] | None = None) -> Standing | None:
        if self._base is None:
            return None
        try:
            return self._answer(path, body)
        except NO_ANSWER as error:
            _log_silence(error)
            return None

    def _answer(self, path: str, body: dict[str, Any] | None = None) -> Standing:
        names = ("Authorization", auth.PLAN_HEADER)
        headers = {name: self._headers[name] for name in names if name in self._headers}
        data = None if body is None else json.dumps(body).encode()
        request = urllib.request.Request(f"{self._base}/usage/{path}", data, {**headers, "Content-Type": "application/json"})  # noqa: S310
        answer = self._send(request)
        return Standing(int(answer["left"]), str(answer["renews"]), bool(answer["counted"]))


class Usage:
    def __init__(self, base: str | None, send: Callable[[urllib.request.Request], Any] = _send) -> None:
        self._base = base.rstrip("/") if base else None
        self._send = send
        self._key: bytes | None = None
        self._lock = threading.Lock()

    def receipt(self, store: job_store.Store, name: str) -> str:
        """The name `name` (an upload's hash, a job's id) is counted under, the same in every copy of the server: signed with a
        key that lies with the jobs and goes nowhere, since the player knows the name and may tell the API too. A store that
        does not answer gives a receipt of this once."""
        if self._base is None:
            return ""
        try:
            key = self._stored_key(store)
        except Exception as error:  # whatever the storage throws, the music is read
            _log.warning("The usage key could not be read: %s.", type(error).__name__)
            key = secrets.token_bytes(32)
        return hmac.new(key, name.encode(), hashlib.sha256).hexdigest()

    def _stored_key(self, store: job_store.Store) -> bytes:
        with self._lock:
            if self._key is None:
                if store.read(KEY_NAME) is None:
                    store.write(KEY_NAME, secrets.token_bytes(32))
                # Read again: of two copies that start at once, both take the key written last, give or take a moment.
                self._key = store.read(KEY_NAME)
            assert self._key is not None
            return self._key

    def month(self, headers: Mapping[str, str], counted: bool = True) -> Month:
        return Month(self._base if counted else None, headers, self._send)


def from_environment() -> Usage:
    return Usage(os.environ.get("USAGE_API"))


def seconds_of(heard: float, overlap: str | None) -> int:
    """The whole seconds of a recording's part that count: what was heard without what its neighbours hear too."""
    try:
        shared = min(MOST_OVERLAP, max(0.0, float(overlap or 0)))
    except ValueError:
        shared = 0.0
    return max(1, round(heard - shared))


def pages_read(result: dict[str, Any]) -> int:
    """How many pages of a job's result at least one engine read."""
    return sum(any(reading["state"] == "read" for reading in page["engines"].values()) for page in result["pages"])
