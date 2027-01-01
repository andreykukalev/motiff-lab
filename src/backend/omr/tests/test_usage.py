"""What a player reads is counted in their month by the Motiff Lab API (decision record 0053)."""

import http.client
import json
from pathlib import Path

import pytest

from app import probe
from app.job_store import FolderStore
from app.transcribe import TranscribeError, Transcription
from app.usage import PAGES, SECONDS, Usage, pages_read, seconds_of
from tests.test_app import pdf, png
from tests.test_jobs import app_client, wait_until_finished
from tests.test_probe import KEY, PROBE, Players
from tests.test_transcribe import MIDI, RECORDING, client

ME = {"Authorization": "Bearer me", "Motiff-Plan": "pro"}


class Api:
    """The Motiff Lab API's side: one month, asked and told as UsageEndpoints is."""

    def __init__(self, pages=100, seconds=3600) -> None:
        self.left = {PAGES: pages, SECONDS: seconds}
        self.counted: dict[str, int] = {}
        self.callers: list[dict[str, str]] = []
        self.down = None

    def __call__(self, request):
        if self.down is not None:
            return self.down()
        self.callers.append(dict(request.header_items()))
        path, _, query = request.full_url.removeprefix("https://api.example/usage/").partition("?receipt=")
        if request.data is not None:
            taken = json.loads(request.data)
            query = taken["receipt"]
            if query not in self.counted:
                self.counted[query] = taken["amount"]
                self.left[path] = max(0, self.left[path] - taken["amount"])
        return {"left": self.left[path], "renews": "2027-01-31T10:00:00Z", "counted": query in self.counted}

    @property
    def usage(self) -> Usage:
        return Usage("https://api.example/", self)


def hear(api: Api, heard=lambda path, seconds: Transcription(MIDI, 140.2, False), sound=RECORDING, **headers):
    return client(heard, usages=api.usage).post("/transcribe", files={"file": ("recording.wav", sound, "audio/wav")}, headers={**ME, **headers})


def test_a_recordings_part_is_counted_without_its_overlap_and_once_when_sent_again():
    api = Api()
    assert hear(api, **{"Motiff-Overlap": "10"}).status_code == 200
    assert hear(api, **{"Motiff-Overlap": "10"}).status_code == 200
    assert api.left[SECONDS] == 3600 - 130
    assert all(caller["Authorization"] == "Bearer me" and caller["Motiff-plan"] == "pro" for caller in api.callers)
    assert hear(api, sound=RECORDING + b"more").status_code == 200
    assert api.left[SECONDS] == 3600 - 130 - 140


def test_a_recording_that_could_not_be_heard_costs_nothing():
    def fails(path, seconds):
        raise TranscribeError("No notes were heard in this recording.")

    api = Api()
    assert hear(api, fails).status_code == 422
    assert api.counted == {}


def test_when_the_month_is_used_up_nothing_is_heard_but_what_was_counted():
    api = Api(seconds=100)
    assert hear(api).status_code == 200  # the last part goes over the limit
    refused = hear(api, lambda path, seconds: pytest.fail("heard"), sound=RECORDING + b"more")
    assert refused.status_code == 402
    body = refused.json()
    assert (body["code"], body["counter"], body["left"], body["renews"]) == ("limit", SECONDS, 0, "2027-01-31T10:00:00Z")
    assert hear(api).status_code == 200


def raises(error: Exception):
    def down():
        raise error

    return down


@pytest.mark.parametrize("down", [raises(TimeoutError()), raises(http.client.IncompleteRead(b"{")), raises(http.client.BadStatusLine("?")), lambda: {}, lambda: None, lambda: "left"])
def test_when_the_counter_does_not_answer_the_music_is_read(caplog, down):
    api = Api()
    api.down = down
    assert hear(api).status_code == 200
    assert "did not answer" in caplog.text and "Bearer" not in caplog.text


def test_an_address_without_its_scheme_stops_nothing():
    assert client(usages=Usage("api.example")).post("/transcribe", files={"file": ("recording.wav", RECORDING, "audio/wav")}, headers=ME).status_code == 200


def test_what_is_read_is_named_so_that_the_player_cannot_name_it_first(tmp_path: Path):
    store = FolderStore(tmp_path)
    here, another_copy = Api().usage, Api().usage
    assert here.receipt(store, "job") == another_copy.receipt(store, "job") != "job"
    assert here.receipt(store, "other") != here.receipt(store, "job")
    assert Api().usage.receipt(FolderStore(tmp_path / "other"), "job") != here.receipt(store, "job")

    class Down(FolderStore):
        def read(self, name):
            raise OSError

    assert Api().usage.receipt(Down(tmp_path / "down"), "job")


@pytest.mark.parametrize("heard, overlap, counted", [(140.2, None, 140), (140.2, "10", 130), (140.2, "600", 130), (140.2, "-5", 140), (140.2, "nan", 140), (140.2, "x", 140), (4.0, "10", 1)])
def test_the_seconds_that_count(heard, overlap, counted):
    assert seconds_of(heard, overlap) == counted


def test_a_jobs_pages_are_counted_when_its_result_is_taken_and_once(tmp_path: Path):
    api = Api()
    with app_client(tmp_path, verify=Players(), usages=api.usage) as jobs:
        made = jobs.post("/jobs", files={"file": ("score.pdf", pdf(2), "application/pdf")}, headers=ME).headers["location"]
        wait_until_finished(jobs, made, ME)
        assert api.left[PAGES] == 100
        assert jobs.get(f"{made}/result", headers=ME).status_code == 200
        api.left[PAGES] = 0
        assert jobs.get(f"{made}/result", headers=ME).status_code == 200
        assert list(api.counted.values()) == [2]


def test_a_job_larger_than_what_is_left_is_refused_with_what_is_left(tmp_path: Path):
    api = Api(pages=1)
    jobs = app_client(tmp_path, verify=Players(), usages=api.usage)
    refused = jobs.post("/jobs", files={"file": ("score.pdf", pdf(2), "application/pdf")}, headers=ME)
    assert refused.status_code == 402 and refused.json()["left"] == 1
    assert jobs.post("/jobs", files={"file": ("score.pdf", pdf(2), "application/pdf")}, data={"pages": "2"}, headers=ME).status_code == 202


def test_a_result_is_kept_back_when_the_month_was_used_up_meanwhile(tmp_path: Path):
    api = Api()
    with app_client(tmp_path, verify=Players(), usages=api.usage) as jobs:
        made = jobs.post("/jobs", files={"file": ("photo.png", png(), "image/png")}, headers=ME).headers["location"]
        wait_until_finished(jobs, made, ME)
        api.left[PAGES] = 0
        assert jobs.get(f"{made}/result", headers=ME).json()["code"] == "limit"
        api.left[PAGES] = 1
        assert jobs.get(f"{made}/result", headers=ME).status_code == 200


def test_the_probe_is_not_counted(tmp_path: Path):
    api = Api()
    with app_client(tmp_path, verify=Players(), probes=probe.Probe(KEY), usages=api.usage) as jobs:
        made = jobs.post("/jobs", files={"file": ("photo.png", png(), "image/png")}, headers=PROBE).headers["location"]
        wait_until_finished(jobs, made, PROBE)
        assert jobs.get(f"{made}/result", headers=PROBE).status_code == 200
    assert api.callers == []


def test_a_page_no_engine_read_does_not_count():
    page = {"page": 1, "engines": {"homr": {"state": "not_read"}, "copisteria": {"state": "read"}}}
    none = {"page": 2, "engines": {"homr": {"state": "not_read"}, "copisteria": {"state": "not_read"}}}
    assert pages_read({"pages": [page, none]}) == 1


def test_pages_read_in_one_request_are_counted_too():
    api = Api(pages=1)
    reader = client(usages=api.usage)
    assert reader.post("/recognise", files={"file": ("score.pdf", pdf(2), "application/pdf")}, headers=ME).status_code == 402
    assert reader.post("/recognise", files={"file": ("photo.png", png(), "image/png")}, headers=ME).status_code == 200
    assert api.left[PAGES] == 0
