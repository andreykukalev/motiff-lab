import json
import logging
import threading
from concurrent.futures import ThreadPoolExecutor
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

from app import pages, probe
from app.auth import AuthError
from app.job_store import FolderStore
from app.jobs import owner_of
from tests.test_app import pdf
from tests.test_jobs import app_client, wait_until_finished

KEY = "k" * 40
PROBE = {probe.HEADER: KEY}
FIXTURES = Path(__file__).parent / "fixtures" / "probe"
FUR_ELISE = Path(__file__).parents[3] / "shared" / "Playback" / "FurElise.musicxml"


@pytest.fixture(autouse=True)
def no_key_in_the_environment_and_a_fresh_refusal_log(monkeypatch):
    monkeypatch.delenv("PROBE_KEY", raising=False)
    monkeypatch.setattr(probe, "_last_refusal", None)
    monkeypatch.setattr(probe, "_unlogged", 0)


class Players:
    """A hosted server's sign-in: "Bearer <player>" is that player, and every check is noted."""

    def __init__(self) -> None:
        self.checked: list[str | None] = []

    def __call__(self, authorization, choice):
        self.checked.append(authorization)
        if not authorization:
            raise AuthError("Sign in to have Motiff Lab's server read your music.")
        return authorization.removeprefix("Bearer ")


def hosted(tmp_path: Path, probes=None, players=None):
    return app_client(tmp_path, verify=players or Players(), probes=probes)


def send(client, headers, file=None, **data):
    return client.post("/jobs", files={"file": ("probe.pdf", file or pdf(1), "application/pdf")}, data=data, headers=headers)


def test_the_probe_key_takes_a_job_through_the_same_path_as_a_player_without_a_sign_in(tmp_path: Path, caplog):
    players = Players()
    with hosted(tmp_path, probe.Probe(KEY), players) as client, caplog.at_level(logging.INFO, logger="motiff.probe"):
        made = send(client, PROBE)
        assert made.status_code == 202
        assert wait_until_finished(client, made.headers["location"], PROBE)["state"] == "done"
        result = client.get(f"{made.headers['location']}/result", headers=PROBE)
        assert result.status_code == 200
        assert set(result.json()["pages"][0]["engines"]) == {"homr", "copisteria"}
        assert client.delete(made.headers["location"], headers=PROBE).status_code == 204
    # Nobody's sign-in was asked, so no player's plan or anything counted for a player was touched.
    assert players.checked == []
    assert f"Probe: scan job {made.json()['id']} made." in caplog.text
    assert KEY not in caplog.text


@pytest.mark.parametrize("probes", [probe.Probe(KEY), None], ids=["wrong key", "no key set"])
def test_a_wrong_key_or_a_server_without_one_refuses_the_probe_whatever_else_the_request_has(tmp_path: Path, probes, caplog):
    players = Players()
    client = hosted(tmp_path, probes, players)
    with caplog.at_level(logging.INFO, logger="motiff.probe"):
        refused = send(client, {probe.HEADER: KEY[:-1] + "x", "Authorization": "Bearer player-a"})
    assert (refused.status_code, refused.json()) == (401, {"message": "The probe key is not valid.", "code": "probe"})
    assert players.checked == []
    assert "Probe: refused" in caplog.text


def test_a_probe_job_is_nobody_s_and_reaches_no_player_s_job(tmp_path: Path):
    client = hosted(tmp_path, probe.Probe(KEY))
    player = {"Authorization": "Bearer player-a"}
    probes_job = send(client, PROBE).headers["location"]
    players_job = send(client, player).headers["location"]
    assert client.get(probes_job, headers=player).status_code == 404
    assert client.get(players_job, headers=PROBE).status_code == 404
    record = json.loads((tmp_path / "store" / "blobs" / probes_job.strip("/") / "job.json").read_text())
    assert record["owner"] == owner_of(probe.PRINCIPAL) != owner_of("player-a")


def test_a_probe_sends_at_most_two_pages(tmp_path: Path):
    client = hosted(tmp_path, probe.Probe(KEY))
    refused = send(client, PROBE, pdf(3))
    assert (refused.status_code, refused.json()["message"]) == (422, "This PDF has 3 pages. Scanning reads up to 2 pages at a time.")
    assert send(client, PROBE, pdf(3), pages="1,2,3").status_code == 422
    assert send(client, PROBE, pdf(3), pages="2,3").status_code == 202
    assert send(client, {"Authorization": "Bearer player-a"}, pdf(3)).status_code == 202


def test_a_probe_makes_a_few_jobs_a_day_on_every_copy_of_the_server(tmp_path: Path):
    first = hosted(tmp_path, probe.Probe(KEY, per_day=2))
    assert send(first, PROBE).status_code == 202
    # Another copy of the server, or one woken from zero, counts in the same store.
    second = hosted(tmp_path, probe.Probe(KEY, per_day=2))
    assert send(second, PROBE).status_code == 202
    refused = send(second, PROBE)
    assert (refused.status_code, refused.json()["code"]) == (429, "probe")
    assert send(first, {"Authorization": "Bearer player-a"}).status_code == 202


def test_the_day_s_count_forgets_jobs_a_day_old(tmp_path: Path):
    store, limited = FolderStore(tmp_path / "store"), probe.Probe(KEY, per_day=2)
    assert limited.admit(store, 1000.0) and limited.admit(store, 2000.0)
    assert not limited.admit(store, 1000.0 + 24 * 3600 - 1)
    assert limited.admit(store, 1000.0 + 24 * 3600)
    assert not limited.admit(store, 1000.0 + 24 * 3600 + 1)


def test_parallel_probes_on_one_copy_get_exactly_the_day_s_places(tmp_path: Path):
    store, limited = FolderStore(tmp_path / "store"), probe.Probe(KEY, per_day=10)
    start = threading.Barrier(50)

    def admit(_: int) -> bool:
        start.wait()
        return limited.admit(store, 1000.0)

    with ThreadPoolExecutor(max_workers=50) as pool:
        admitted = list(pool.map(admit, range(50)))
    assert admitted.count(True) == 10
    assert not limited.admit(store, 1000.0)


@pytest.mark.parametrize("kept", [b"not json", b'{"a": 1}', b'["x", null]', b""])
def test_a_count_that_cannot_be_read_counts_as_none(tmp_path: Path, kept):
    store = FolderStore(tmp_path / "store")
    store.write("probes/recent.json", kept)
    assert probe.Probe(KEY, per_day=1).admit(store, 1000.0)
    assert json.loads(store.read("probes/recent.json") or b"") == [1000.0]


def test_refused_probes_get_a_line_a_minute_with_how_many_more(caplog):
    times = iter([0.0, 10.0, 20.0, 59.0, 61.0, 62.0]).__next__
    with caplog.at_level(logging.INFO, logger="motiff.probe"):
        for _ in range(6):
            probe.log_refused("the key is wrong", times)
    assert [record.getMessage() for record in caplog.records] == [
        "Probe: refused, the key is wrong.",
        "Probe: refused, the key is wrong (and 3 more refused since the last line).",
    ]


def test_on_the_player_s_own_computer_the_header_changes_nothing(tmp_path: Path):
    client = app_client(tmp_path, probes=None)
    assert send(client, {probe.HEADER: "anything"}, pdf(3)).status_code == 202


@pytest.mark.parametrize("key, has", [("", False), ("  ", False), ("short", False), (KEY, True)])
def test_the_key_comes_from_the_environment_and_a_short_one_is_none(monkeypatch, key, has):
    monkeypatch.setenv("PROBE_KEY", key)
    found = probe.from_environment()
    assert (found is not None) is has
    if found is not None:
        assert found.matches(KEY) and not found.matches(KEY + "k") and not found.matches("ключ")


def test_the_probe_s_page_is_one_public_domain_page_and_its_expected_reading_is_the_edition_s(tmp_path: Path):
    expected = json.loads((FIXTURES / "expected.json").read_text())
    data = (FIXTURES / expected["file"]).read_bytes()
    assert pages.count_pages(pages.sniff(data)) == expected["pages"] == 1
    assert send(hosted(tmp_path, probe.Probe(KEY)), PROBE, data).status_code == 202

    first, last = expected["measures"]
    measures = ET.parse(FUR_ELISE).getroot().findall("part/measure")[first : last + 1]
    assert [measure.get("number") for measure in measures] == [str(number) for number in range(first, last + 1)]
    notes = [note for measure in measures for note in measure.findall("note") if note.find("pitch") is not None]
    assert len(notes) == expected["notes"] and expected["minNotes"] <= expected["notes"]
    upper = [_name(note) for note in notes if note.findtext("staff") == "1" and note.find("chord") is None]
    assert upper[: len(expected["firstPitches"])] == expected["firstPitches"]


def _name(note: ET.Element) -> str:
    alter = {"1": "#", "-1": "b"}.get(note.findtext("pitch/alter") or "", "")
    return f"{note.findtext('pitch/step')}{alter}{note.findtext('pitch/octave')}"
