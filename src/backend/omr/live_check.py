"""The live check of the hosted scan servers (version 1.8): sends the probe's page through the same job path as the iPad
and checks that notes come back. Run by .github/workflows/scan-check.yml once a day and before each version's tag.

For each server named (Test and Main, their addresses from the iPad's Account.json): wakes it (GET /health, while the
Container App starts from zero), makes a job of tests/fixtures/probe's page with the probe key in the Motiff-Probe
header in place of a sign-in (app/probe.py), waits for it, reads the result, deletes the job, and compares the readings
with expected.json: at least one engine reads at least minNotes notes and its upper staff begins with firstPitches.
A failure says which of these it is: the address is unreachable, the probe is refused, no notes came back, or the notes
are wrong. Standard library only, so the workflow needs nothing installed.

    SCAN_PROBE_KEY=… python live_check.py --server Test --server Main
"""

from __future__ import annotations

import argparse
import http.client
import json
import os
import secrets
import socket
import sys
import time
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
ACCOUNT = HERE.parents[2] / "src" / "ipad" / "App" / "MotiffLab" / "Account.json"
FIXTURE = HERE / "tests" / "fixtures" / "probe"
PROBE_HEADER = "Motiff-Probe"  # app/probe.py HEADER

UNREACHABLE, REFUSED, NO_NOTES, WRONG_NOTES = "address unreachable", "probe refused", "no notes", "wrong notes"
# A job is sent again only when nothing of it reached the server (the same rule as the iPad's, ScanJobAnswer.reachedNothing):
# a resend after a lost answer may make a second job, and each one is one of the server's 10 probe jobs a day.
NOT_SENT, NO_ANSWER = 0, -1
_RESEND = (NOT_SENT, 502, 503)


class CheckFailed(Exception):
    def __init__(self, kind: str, message: str) -> None:
        super().__init__(f"{kind}: {message}")
        self.kind = kind


@dataclass(frozen=True)
class Limits:
    wake_seconds: float = 240.0  # the iPad waits 120 s for /health; a cold start pulls a 7 GB image too
    job_seconds: float = 900.0  # one page by four engines takes about 2½ minutes on a copy that is awake
    poll_seconds: float = 5.0
    request_seconds: float = 30.0


Answer = tuple[int, bytes]  # the HTTP status, NOT_SENT or NO_ANSWER, and the body
Send = Callable[[str, str, dict[str, str], bytes | None, float], Answer]
Call = Callable[..., Answer]  # check's own call: method, path, body, headers


def send(method: str, url: str, headers: dict[str, str], body: bytes | None, timeout: float) -> Answer:
    """The answer; NOT_SENT when no connection was made (refused, no such host), NO_ANSWER when the request may have
    reached the server but its answer did not come back whole (a time-out, a reset, a cut body)."""
    request = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:  # noqa: S310 (https addresses from Account.json)
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        try:
            return error.code, error.read()
        except (OSError, http.client.HTTPException):
            return error.code, b""
    except urllib.error.URLError as error:
        return (NOT_SENT if isinstance(error.reason, (ConnectionRefusedError, socket.gaierror)) else NO_ANSWER), b""
    except (OSError, http.client.HTTPException):
        return NO_ANSWER, b""


def addresses(account: Path = ACCOUNT) -> dict[str, str]:
    """The iPad's scan servers: Main (Account.Scan) and Test (Environments.Test.Scan)."""
    data = json.loads(account.read_text())
    return {"Main": data["Account"]["Scan"].rstrip("/"), "Test": data["Environments"]["Test"]["Scan"].rstrip("/")}


def check(
    base: str,
    key: str,
    send: Send = send,
    limits: Limits = Limits(),
    clock: Callable[[], float] = time.monotonic,
    sleep: Callable[[float], None] = time.sleep,
) -> str:
    """Runs the check on one server; returns what was found, or raises CheckFailed."""
    expected = json.loads((FIXTURE / "expected.json").read_text())
    probe = {PROBE_HEADER: key}

    def call(method: str, path: str, body: bytes | None = None, headers: dict[str, str] | None = None) -> Answer:
        return send(method, f"{base}{path}", {**probe, **(headers or {})}, body, limits.request_seconds)

    woken = _wake(base, call, limits, clock, sleep)
    boundary = secrets.token_hex(16)
    upload = _form(boundary, expected["file"], (FIXTURE / expected["file"]).read_bytes())
    form = {"Content-Type": f"multipart/form-data; boundary={boundary}"}
    deadline = clock() + limits.wake_seconds
    while True:
        status, body = call("POST", "/jobs", upload, form)
        if status not in _RESEND or clock() >= deadline:
            break
        sleep(limits.poll_seconds)
    if status in (401, 403, 429):
        raise CheckFailed(REFUSED, f"POST /jobs answered {status}: {_message(body)}")
    if status != 202:
        raise CheckFailed(UNREACHABLE, f"POST /jobs answered {_status(status)}: {_message(body)}")
    location = None
    try:
        location = _location(body)
        state = _wait(location, call, limits, clock, sleep)
        status, body = call("GET", f"{location}/result")
        try:
            result = json.loads(body) if status == 200 else None
        except ValueError:
            result = None
        if result is None:
            raise CheckFailed(NO_NOTES, f"the job ended {state}, and its result answered {_status(status)}: {_message(body)}")
        return f"{woken} {evaluate(result, expected)}"
    finally:
        if location is not None:
            call("DELETE", location)


def _location(body: bytes) -> str:
    """The job's status address from POST /jobs's answer, or from its id alone."""
    try:
        made = json.loads(body)
        return str(made.get("status") or f"/jobs/{made['id']}")
    except (ValueError, KeyError, AttributeError, TypeError):
        raise CheckFailed(UNREACHABLE, f"POST /jobs answered 202 without a job: {_message(body)}") from None


def _status(status: int) -> str:
    return {NOT_SENT: "nothing (no connection)", NO_ANSWER: "nothing in time (the job may have been made)"}.get(status, str(status))


def _wake(base: str, call: Call, limits: Limits, clock: Callable[[], float], sleep: Callable[[float], None]) -> str:
    start = clock()
    while True:
        status, _ = call("GET", "/health")
        if status == 200:
            return f"Awake in {clock() - start:.0f} s."
        if clock() - start >= limits.wake_seconds:
            raise CheckFailed(UNREACHABLE, f"{base}/health answered {_status(status)} for {limits.wake_seconds:.0f} s.")
        sleep(limits.poll_seconds)


def _wait(location: str, call: Call, limits: Limits, clock: Callable[[], float], sleep: Callable[[float], None]) -> str:
    """Polls the job until it is done or failed; a missed poll (the copy restarting) is tried again."""
    deadline = clock() + limits.job_seconds
    while clock() < deadline:
        status, body = call("GET", location)
        if status in (401, 403):
            raise CheckFailed(REFUSED, f"GET {location} answered {status}: {_message(body)}")
        if status == 404:
            raise CheckFailed(NO_NOTES, f"the job was lost: GET {location} answered 404: {_message(body)}")
        if status == 200 and (state := _state(body)) in ("done", "failed"):
            return state
        sleep(limits.poll_seconds)
    raise CheckFailed(NO_NOTES, f"the job did not finish in {limits.job_seconds / 60:.0f} minutes.")


def _state(body: bytes) -> str | None:
    try:
        return str(json.loads(body)["state"])
    except (ValueError, KeyError, TypeError):
        return None  # a garbled poll counts as missed


def evaluate(result: dict, expected: dict) -> str:
    """Passes when any engine's reading has enough notes and its upper staff begins as expected; says what each read."""
    first = expected["firstPitches"]
    readings = {
        engine: reading["musicxml"]
        for page in result["pages"]
        for engine, reading in page["engines"].items()
        if reading.get("musicxml")
    }
    if not readings:
        why = "; ".join(
            f"{engine}: {reading.get('message') or reading.get('state')}"
            for page in result["pages"]
            for engine, reading in page["engines"].items()
        )
        raise CheckFailed(NO_NOTES, f"no engine read the page ({why or 'no readings'}).")
    found = {engine: notes(musicxml) for engine, musicxml in readings.items()}
    lines = [f"{engine} {count} notes, starting {' '.join(upper[: len(first)]) or 'with none'}" for engine, (count, upper) in found.items()]
    if any(count >= expected["minNotes"] and upper[: len(first)] == first for count, upper in found.values()):
        return f"Notes as expected: {'; '.join(lines)}."
    raise CheckFailed(
        WRONG_NOTES, f"no engine read at least {expected['minNotes']} notes starting {' '.join(first)}: {'; '.join(lines)}."
    )


def notes(musicxml: str) -> tuple[int, list[str]]:
    """The pitched notes a reading has (chord notes counted), and its first part's upper staff as names such as D#5."""
    try:
        root = ET.fromstring(musicxml.encode())
    except ET.ParseError:
        return 0, []
    parts = [element for element in root.iter() if _local(element) == "part"]
    count = sum(1 for element in root.iter() if _local(element) == "note" and _child(element, "pitch") is not None)
    upper = []
    for note in (element for element in (parts[0].iter() if parts else []) if _local(element) == "note"):
        pitch, staff = _child(note, "pitch"), _child(note, "staff")
        if pitch is not None and _child(note, "chord") is None and (staff is None or (staff.text or "").strip() == "1"):
            upper.append(_name(pitch))
    return count, upper


def _name(pitch: ET.Element) -> str:
    alter = {"1": "#", "-1": "b", "2": "##", "-2": "bb"}.get(_text(pitch, "alter"), "")
    return f"{_text(pitch, 'step')}{alter}{_text(pitch, 'octave')}"


def _local(element: ET.Element) -> str:
    return element.tag.rsplit("}", 1)[-1] if isinstance(element.tag, str) else ""


def _child(element: ET.Element, name: str) -> ET.Element | None:
    return next((child for child in element if _local(child) == name), None)


def _text(element: ET.Element, name: str) -> str:
    child = _child(element, name)
    return (child.text or "").strip() if child is not None else ""


def _message(body: bytes) -> str:
    try:
        return str(json.loads(body).get("message", ""))[:200]
    except (ValueError, AttributeError):
        return body[:200].decode(errors="replace")


def _form(boundary: str, name: str, data: bytes) -> bytes:
    head = f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\nContent-Type: application/pdf\r\n\r\n'
    return head.encode() + data + f"\r\n--{boundary}--\r\n".encode()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="The live check of the hosted scan servers.")
    parser.add_argument("--server", action="append", choices=["Test", "Main"], required=True)
    parser.add_argument("--account", type=Path, default=ACCOUNT)
    arguments = parser.parse_args(argv)
    key = os.environ.get("SCAN_PROBE_KEY", "").strip()
    servers = addresses(arguments.account)
    failed = 0
    for name in arguments.server:
        title = f"{name} scan server, {servers[name]}"
        try:
            if not key:
                raise CheckFailed(REFUSED, "SCAN_PROBE_KEY is empty: run infra/azure/scan-probe.ps1 (infra/README.md, The probe key).")
            line = f"{title}: {check(servers[name], key)}"
        except CheckFailed as error:
            failed += 1
            print(f"::error title={name} scan server: {error.kind}::{servers[name]}: {error}")
            line = f"{title}: **{error.kind}**. {error}"
        print(line)
        if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
            with open(summary, "a") as file:
                file.write(f"- {line}\n")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
