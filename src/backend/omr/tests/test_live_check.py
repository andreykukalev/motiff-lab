import json
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import pytest

import live_check
from live_check import NO_ANSWER, NO_NOTES, NOT_SENT, REFUSED, UNREACHABLE, WRONG_NOTES, CheckFailed, Limits, check, notes, send

KEY = "k" * 43
QUICK = Limits(wake_seconds=2.0, job_seconds=3.0, poll_seconds=0.01, request_seconds=2.0)
FUR_ELISE = (Path(__file__).parents[3] / "shared" / "Playback" / "FurElise.musicxml").read_text()


def reading(musicxml=None, state="read"):
    return {"state": state, "musicxml": musicxml} if musicxml else {"state": "not_read", "message": "No music staves were found."}


class Fake:
    """A scan server on this computer that answers as the hosted one: sleeping for `asleep` health checks, then
    taking the probe's job, reading it for `polls` polls and giving `engines` as its result."""

    def __init__(self, engines, asleep=1, polls=2, refuse=None, before=(), made=None, lost=False) -> None:
        self.engines, self.asleep, self.polls, self.refuse = engines, asleep, polls, refuse
        self.before = list(before)  # what POST /jobs answers before it makes the job
        self.made, self.lost = made or {"id": "j1", "status": "/jobs/j1"}, lost
        self.seen: list[str] = []
        self.uploads: list[bytes] = []
        fake = self

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, format: str, *args: object) -> None:
                pass

            def answer(self, status: int, body: dict | None = None) -> None:
                data = json.dumps(body or {}).encode()
                self.send_response(status)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)

            def do_GET(self) -> None:
                fake.seen.append(f"GET {self.path}")
                if self.path == "/health":
                    fake.asleep -= 1
                    return self.answer(503 if fake.asleep >= 0 else 200)
                if self.path == "/slow":
                    time.sleep(1.0)
                    return self.answer(200)
                if self.path == "/cut":
                    self.send_response(200)
                    self.send_header("Content-Length", "100")
                    self.end_headers()
                    self.wfile.write(b"short")
                    return None
                if fake.lost:
                    return self.answer(404, {"message": "There is no such scan job.", "code": "job"})
                if self.headers.get("Motiff-Probe") != KEY:
                    return self.answer(401, {"message": "The probe key is not valid.", "code": "probe"})
                if self.path == "/jobs/j1":
                    fake.polls -= 1
                    return self.answer(200, {"state": "running" if fake.polls > 0 else "done"})
                if self.path == "/jobs/j1/result":
                    return self.answer(200, {"id": "j1", "pages": [{"page": 1, "engines": fake.engines}]})
                return self.answer(404)

            def do_POST(self) -> None:
                fake.seen.append(f"POST {self.path}")
                body = self.rfile.read(int(self.headers["Content-Length"]))
                fake.uploads.append(body)
                if fake.refuse or self.headers.get("Motiff-Probe") != KEY:
                    return self.answer(fake.refuse or 401, {"message": "The probe key is not valid.", "code": "probe"})
                if fake.before:
                    return self.answer(fake.before.pop(0))
                self.answer(202, fake.made)

            def do_DELETE(self) -> None:
                fake.seen.append(f"DELETE {self.path}")
                self.answer(204)

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.base = f"http://127.0.0.1:{self.server.server_port}"

    def close(self) -> None:
        self.server.shutdown()
        self.server.server_close()


@pytest.fixture
def fake():
    made: list[Fake] = []

    def make(engines, **settings) -> Fake:
        made.append(Fake(engines, **settings))
        return made[-1]

    yield make
    for server in made:
        server.close()


def test_a_server_that_reads_the_page_passes_and_the_job_is_deleted(fake):
    server = fake({"homr": reading(FUR_ELISE), "copisteria": reading()})
    found = check(server.base, KEY, limits=QUICK)
    assert found.startswith("Awake in") and "Notes as expected: homr " in found
    assert b"%PDF" in server.uploads[0] and b'filename="fur-elise-page-1.pdf"' in server.uploads[0]
    assert server.seen[:2] == ["GET /health", "GET /health"]
    assert server.seen[-2:] == ["GET /jobs/j1/result", "DELETE /jobs/j1"]


@pytest.mark.parametrize("status", [401, 403, 429])
def test_a_refused_probe_says_so_and_leaves_no_job(fake, status):
    server = fake({}, refuse=status)
    with pytest.raises(CheckFailed) as failed:
        check(server.base, KEY, limits=QUICK)
    assert failed.value.kind == REFUSED and "The probe key is not valid." in str(failed.value)
    assert not any(seen.startswith("DELETE") for seen in server.seen)


def test_a_server_that_stays_asleep_or_is_not_there_is_unreachable(fake):
    asleep = fake({}, asleep=10_000)
    for base in (asleep.base, "http://127.0.0.1:9"):
        with pytest.raises(CheckFailed) as failed:
            check(base, KEY, limits=Limits(wake_seconds=0.2, poll_seconds=0.01, request_seconds=1.0))
        assert failed.value.kind == UNREACHABLE


def test_a_job_no_engine_could_read_has_no_notes_and_is_deleted(fake):
    server = fake({"homr": reading(), "copisteria": reading()})
    with pytest.raises(CheckFailed) as failed:
        check(server.base, KEY, limits=QUICK)
    assert failed.value.kind == NO_NOTES and "homr: No music staves were found." in str(failed.value)
    assert server.seen[-1] == "DELETE /jobs/j1"


def test_a_job_that_never_finishes_has_no_notes_and_is_deleted(fake):
    server = fake({}, polls=10_000)
    with pytest.raises(CheckFailed) as failed:
        check(server.base, KEY, limits=Limits(wake_seconds=2.0, job_seconds=0.3, poll_seconds=0.01))
    assert failed.value.kind == NO_NOTES and "did not finish" in str(failed.value)
    assert server.seen[-1] == "DELETE /jobs/j1"


def test_too_few_notes_or_another_beginning_are_wrong_notes(fake):
    wrong = FUR_ELISE.replace("<step>E</step>", "<step>F</step>", 1)
    few = _score("".join(_note("E", 5) for _ in range(5)))
    server = fake({"homr": reading(wrong), "audiveris": reading(few)})
    with pytest.raises(CheckFailed) as failed:
        check(server.base, KEY, limits=QUICK)
    assert failed.value.kind == WRONG_NOTES
    assert "homr 905 notes, starting F5 D#5" in str(failed.value) and "audiveris 5 notes, starting E5 E5" in str(failed.value)


def test_the_real_server_takes_the_check_s_upload_with_the_probe_key(tmp_path):
    # The scan server itself, its engines replaced by stand-ins that read a page as two short measures: the path holds,
    # and their reading is honestly too short.
    from app import probe
    from tests.test_jobs import app_client

    with app_client(tmp_path, verify=lambda authorization, choice: "player", probes=probe.Probe(KEY)) as client:

        def send(method, url, headers, body, timeout):
            answer = client.request(method, url.removeprefix("http://scan"), headers=headers, content=body)
            return answer.status_code, answer.content

        with pytest.raises(CheckFailed) as failed:
            check("http://scan", KEY, send=send, limits=Limits(wake_seconds=2.0, job_seconds=20.0, poll_seconds=0.05))
        assert failed.value.kind == WRONG_NOTES and "homr 0 notes" in str(failed.value)
        jobs = tmp_path / "store" / "blobs" / "jobs"
        assert not jobs.exists() or not any(jobs.iterdir())
        with pytest.raises(CheckFailed) as refused:
            check("http://scan", "wrong" * 10, send=send, limits=QUICK)
        assert refused.value.kind == REFUSED


def posts(server: Fake) -> int:
    return server.seen.count("POST /jobs")


@pytest.mark.parametrize("before", [[502, 503], [504]], ids=["nothing reached it", "it may have the job"])
def test_a_job_is_sent_again_only_when_nothing_of_it_reached_the_server(fake, before):
    server = fake({"homr": reading(FUR_ELISE)}, before=before)
    if 504 in before:
        with pytest.raises(CheckFailed) as failed:
            check(server.base, KEY, limits=QUICK)
        assert failed.value.kind == UNREACHABLE and posts(server) == 1
    else:
        assert "Notes as expected" in check(server.base, KEY, limits=QUICK)
        assert posts(server) == 3


@pytest.mark.parametrize("lost, sent_again", [(NOT_SENT, True), (NO_ANSWER, False)])
def test_a_post_without_a_connection_is_sent_again_and_one_without_an_answer_is_not(fake, lost, sent_again):
    server = fake({"homr": reading(FUR_ELISE)})
    first = [True]

    def flaky(method, url, headers, body, timeout):
        if method == "POST" and first[0]:
            first[0] = False
            if lost == NO_ANSWER:
                send(method, url, headers, body, timeout)  # it reached the server, the answer was lost
            return lost, b""
        return send(method, url, headers, body, timeout)

    if sent_again:
        assert "Notes as expected" in check(server.base, KEY, send=flaky, limits=QUICK)
        assert posts(server) == 1
    else:
        with pytest.raises(CheckFailed, match="the job may have been made") as failed:
            check(server.base, KEY, send=flaky, limits=QUICK)
        assert failed.value.kind == UNREACHABLE and posts(server) == 1


def test_a_job_made_with_a_bare_answer_is_still_deleted_and_a_garbled_one_is_reported(fake):
    bare = fake({"homr": reading(FUR_ELISE)}, made={"id": "j1"})
    assert "Notes as expected" in check(bare.base, KEY, limits=QUICK)
    assert bare.seen[-1] == "DELETE /jobs/j1"
    garbled = fake({}, made=["no", "job"])
    with pytest.raises(CheckFailed, match="without a job") as failed:
        check(garbled.base, KEY, limits=QUICK)
    assert failed.value.kind == UNREACHABLE


def test_a_lost_job_has_no_notes_at_once(fake):
    server = fake({}, lost=True)
    started = time.monotonic()
    with pytest.raises(CheckFailed, match="the job was lost") as failed:
        check(server.base, KEY, limits=Limits(wake_seconds=2.0, job_seconds=60.0, poll_seconds=0.01))
    assert failed.value.kind == NO_NOTES and time.monotonic() - started < 10
    assert server.seen[-1] == "DELETE /jobs/j1"


def test_send_tells_no_connection_from_a_lost_answer(fake):
    server = fake({})
    assert send("GET", "http://127.0.0.1:9/health", {}, None, 1.0) == (NOT_SENT, b"")
    assert send("GET", f"{server.base}/slow", {}, None, 0.2) == (NO_ANSWER, b"")
    assert send("GET", f"{server.base}/cut", {}, None, 1.0) == (NO_ANSWER, b"")


def test_notes_count_every_pitch_and_take_the_first_part_s_upper_staff():
    score = _score(_note("C", 4, staff=2) + _note("E", 5, alter=1) + _note("G", 5, chord=True) + "<note><rest/></note>" + _note("D", 5, alter=-1))
    assert notes(score) == (4, ["E#5", "Db5"])
    spaced = score.replace("<score-partwise>", '<score-partwise xmlns="http://www.musicxml.org/ns">')
    assert notes(spaced) == (4, ["E#5", "Db5"])
    assert notes("<not xml") == (0, [])


def test_the_command_checks_each_server_from_account_json_and_reports_each(monkeypatch, tmp_path, capsys):
    account = tmp_path / "Account.json"
    account.write_text(json.dumps({"Account": {"Scan": "https://main.example/"}, "Environments": {"Test": {"Scan": "https://test.example"}}}))
    summary = tmp_path / "summary.md"
    checked: list[str] = []

    def fake_check(base: str, key: str) -> str:
        checked.append(base)
        if base == "https://main.example":
            raise CheckFailed(NO_NOTES, "no engine read the page (homr: failed).")
        return "Awake in 3 s. Notes as expected."

    monkeypatch.setattr(live_check, "check", fake_check)
    monkeypatch.setenv("GITHUB_STEP_SUMMARY", str(summary))
    monkeypatch.setenv("SCAN_PROBE_KEY", KEY)
    assert live_check.main(["--server", "Test", "--server", "Main", "--account", str(account)]) == 1
    assert checked == ["https://test.example", "https://main.example"]
    printed = capsys.readouterr().out
    assert "::error title=Main scan server: no notes::https://main.example: no notes: no engine read the page" in printed
    assert "Test scan server, https://test.example: Awake in 3 s. Notes as expected." in summary.read_text()

    monkeypatch.setenv("SCAN_PROBE_KEY", "")
    assert live_check.main(["--server", "Test", "--account", str(account)]) == 1
    assert "probe refused" in capsys.readouterr().out and len(checked) == 2


def test_the_ipad_s_addresses_are_the_servers_checked():
    servers = live_check.addresses()
    assert set(servers) == {"Main", "Test"} and all(address.startswith("https://") for address in servers.values())


def _note(step: str, octave: int, alter: int = 0, staff: int | None = None, chord: bool = False) -> str:
    return (
        f"<note>{'<chord/>' if chord else ''}<pitch><step>{step}</step>{f'<alter>{alter}</alter>' if alter else ''}"
        f"<octave>{octave}</octave></pitch>{f'<staff>{staff}</staff>' if staff else ''}</note>"
    )


def _score(body: str) -> str:
    return f"<score-partwise><part id='P1'><measure number='1'>{body}</measure></part></score-partwise>"
