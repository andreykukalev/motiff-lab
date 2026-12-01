"""The probe key (version 1.8): lets an automated check send a small real PDF through the same scan job path the iPad
uses (POST /jobs, GET /jobs/{id}, GET /jobs/{id}/result, DELETE /jobs/{id}) without a player's sign-in.

Hosted, PROBE_KEY holds the key, a Container App secret (infra/scan.bicep, from the GitHub secret SCAN_PROBE_KEY); with
none, or one shorter than MIN_KEY_LENGTH, there is no probe. The check sends the key in the Motiff-Probe header, compared
in constant time. A probe is nobody's: its jobs belong to PRINCIPAL, which no player's id (the token's oid, a GUID) can
be, so it reaches no player's jobs, plan or anything counted for a player. It may send at most PAGES pages a job and
make at most PER_DAY jobs in a rolling day, counted in the job store so that every copy of the server and a copy woken
from zero see the same count; a leaked key is no free scan service. Within a copy the count is exact (a lock holds the
read and the write together). The store has no conditional writes, so copies counting at the same moment may each admit
a job while only one is kept: at worst PER_DAY a copy running (with scan.bicep's 4 copies, 40), still a cap on cost.
Each probe job is logged as a probe, and refusals at most once a REFUSALS_EVERY seconds with how many there were, so
wrong keys cannot flood the log; never the key or the music.
"""

from __future__ import annotations

import hmac
import json
import logging
import os
import threading
import time
from collections.abc import Callable

from app.job_store import Store

HEADER = "Motiff-Probe"
PRINCIPAL = "probe"
PAGES = 2
PER_DAY = 10
MIN_KEY_LENGTH = 32
_DAY = 24 * 3600.0
_RECENT = "probes/recent.json"  # the times of the probe jobs made in the last day
REFUSALS_EVERY = 60.0

_counting = threading.Lock()
_refusals = threading.Lock()
_last_refusal: float | None = None  # when the last refusal line was written (time.monotonic)
_unlogged = 0  # refusals since then that had no line of their own

_log = logging.getLogger("motiff.probe")
# The server runs without a logging setup of its own, which would drop these lines; they go to the console as uvicorn's.
if not _log.handlers:
    _handler = logging.StreamHandler()
    _handler.setFormatter(logging.Formatter("%(levelname)s:     %(message)s"))
    _log.addHandler(_handler)
    _log.setLevel(logging.INFO)


class Probe:
    def __init__(self, key: str, pages: int = PAGES, per_day: int = PER_DAY) -> None:
        self._key = key.encode()
        self.pages = pages
        self.per_day = per_day

    def matches(self, presented: str) -> bool:
        """Whether the header holds the key, compared in constant time."""
        return hmac.compare_digest(presented.encode(), self._key)

    def admit(self, store: Store, now: float) -> bool:
        """Counts a probe job in the store, or says no when PER_DAY were made in the last day: exactly within this copy,
        at worst PER_DAY a copy across copies counting at the same moment (see above)."""
        with _counting:
            recent = [made for made in _times(store.read(_RECENT)) if now - made < _DAY]
            if len(recent) >= self.per_day:
                return False
            store.write(_RECENT, json.dumps([*recent, now]).encode())
            return True


def _times(data: bytes | None) -> list[float]:
    """The kept times; nothing when there are none or they cannot be read, so a damaged count never stops the server."""
    try:
        kept = json.loads(data) if data is not None else []
    except ValueError:
        return []
    return [made for made in kept if isinstance(made, (int, float))] if isinstance(kept, list) else []


def from_environment() -> Probe | None:
    key = os.environ.get("PROBE_KEY", "").strip()
    if not key:
        return None
    if len(key) < MIN_KEY_LENGTH:
        _log.warning("Probe: the key is shorter than %d characters, so there is no probe.", MIN_KEY_LENGTH)
        return None
    return Probe(key)


def log(event: str, *args: object) -> None:
    """A probe's line in the log: what happened, never the key or the music."""
    _log.info("Probe: " + event, *args)


def log_refused(why: str, clock: Callable[[], float] = time.monotonic) -> None:
    """Logs a refused probe, at most once a REFUSALS_EVERY seconds, with how many were refused without a line since."""
    global _last_refusal, _unlogged
    with _refusals:
        now = clock()
        if _last_refusal is not None and now - _last_refusal < REFUSALS_EVERY:
            _unlogged += 1
            return
        unlogged, _last_refusal, _unlogged = _unlogged, now, 0
    _log.warning("Probe: refused, %s%s.", why, f" (and {unlogged} more refused since the last line)" if unlogged else "")
