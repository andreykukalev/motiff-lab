"""Who has Pro by a subscription (decision record 0053, section 3). The token does not say it, so the Motiff Lab API is asked,
and its yes is remembered for a few minutes: an app waiting for a job asks this server every few seconds."""

from __future__ import annotations

import threading
import time
from collections.abc import Callable, Mapping

from app import auth, usage

REMEMBERED_SECONDS = 300


class Subscribers:
    def __init__(self, usages: usage.Usage, clock: Callable[[], float] = time.monotonic) -> None:
        self._usages = usages
        self._clock = clock
        self._lock = threading.Lock()
        self._until: dict[tuple[str, str | None], float] = {}

    def has(self, player: str, headers: Mapping[str, str]) -> bool | None:
        """Whether the signed-in player has Pro; None when the API does not answer."""
        # A tester's choice is part of the question: another one is asked anew.
        key = (player, auth.choice_of(headers.get(auth.PLAN_HEADER)))
        now = self._clock()
        with self._lock:
            if self._until.get(key, now) > now:
                return True
        said = self._usages.month(headers).is_pro()
        if said:
            with self._lock:
                self._until = {**{one: until for one, until in self._until.items() if until > now}, key: now + REMEMBERED_SECONDS}
        return said
