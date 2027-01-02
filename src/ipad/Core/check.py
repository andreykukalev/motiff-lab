"""Calls the native music-core through its C functions, as the iPad app does (decision records 0019, 0020).

Usage: python3 src/ipad/Core/check.py <MotiffLabCore.so or .dylib> [piece.musicxml]
Publish the library first: dotnet publish src/ipad/Core -c Release -r linux-x64 (or osx-arm64) -o <folder>.
Prints one line per call and exits with 1 when an answer is not what the facade promises.
"""

from __future__ import annotations

import ctypes
import json
import sys
import tempfile
import time
from pathlib import Path

GOES_ON = ctypes.CFUNCTYPE(ctypes.c_int32, ctypes.c_void_p, ctypes.c_int32, ctypes.c_int64)


def main() -> int:
    library = ctypes.CDLL(sys.argv[1])
    piece_path = Path(sys.argv[2] if len(sys.argv) > 2 else Path(__file__).parents[3] / "tests/contracts/elise.musicxml")
    for name in ("ml_version", "ml_open", "ml_call", "ml_package"):
        getattr(library, name).restype = ctypes.c_void_p
    library.ml_open.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int32, ctypes.c_char_p]
    library.ml_call.argtypes = [ctypes.c_int32, ctypes.c_char_p, ctypes.c_char_p]
    library.ml_package.argtypes = [ctypes.c_char_p, ctypes.c_char_p, GOES_ON, ctypes.c_void_p]
    library.ml_close.argtypes = [ctypes.c_int32]
    library.ml_close.restype = ctypes.c_int32
    library.ml_free.argtypes = [ctypes.c_void_p]

    def take(pointer: int | None) -> dict:
        assert pointer, "the library returned NULL"
        try:
            return json.loads(ctypes.string_at(pointer).decode("utf-8"))
        finally:
            library.ml_free(pointer)

    failures = 0

    def check(label: str, condition: bool, answer: dict, started: float) -> None:
        nonlocal failures
        ms = (time.perf_counter() - started) * 1000
        print(f"{'ok  ' if condition else 'FAIL'} {label:<22} {ms:7.1f} ms")
        if not condition:
            failures += 1
            print("     " + json.dumps(answer, ensure_ascii=False)[:400])

    started = time.perf_counter()
    version = take(library.ml_version())
    check("version", version.get("contract", 0) >= 3 and version.get("projectFile", 0) >= 12, version, started)

    data = piece_path.read_bytes()
    started = time.perf_counter()
    opened = take(library.ml_open(piece_path.name.encode(), data, len(data), b'{"language": "ru", "id": "p_check"}'))
    piece = opened.get("piece", 0)
    check("open", piece > 0 and opened.get("summary", {}).get("noteCount", 0) > 0, opened, started)

    def call(name: str, request: str | None = None) -> dict:
        return take(library.ml_call(piece, name.encode(), request.encode() if request else None))

    started = time.perf_counter()
    phrases = call("phrases")
    # The musician's own phrases (contract 18): a piece opens with none, and what the project keeps of them is answered.
    check("phrases", phrases.get("phrases") == [] and list(phrases.get("state", {})) == ["spans", "cuts", "names", "partNames", "remembered"], phrases, started)
    started = time.perf_counter()
    place = '"place": {"onset": 0, "end": 1440}, "name": "трель"'
    labelled = call("labels.edit", '{"add": {' + place + '}, "now": "2026-12-22T12:00:00Z"}')
    unlabelled = call("labels.edit", '{"remove": {' + place + "}}")
    # Labels of приёмы (decision record 0044): a word on a place, and off again, the piece as it was.
    names = [label.get("name") for entry in labelled.get("places", []) for label in entry.get("labels", [])]
    check("labels.edit", names == ["трель"] and unlabelled.get("places") == [] and unlabelled.get("previous") == labelled.get("state"), labelled, started)
    started = time.perf_counter()
    heard = call("ownReading.edit", '{"chord": {"places": [{"onset": 0, "end": 1440}], "step": 2, "type": "major"}, "now": "2026-12-23T12:00:00Z"}')
    unheard = call("ownReading.edit", '{"clearChord": {"onset": 0, "end": 1440}}')
    # The musician's own reading (decision record 0046): a chord on a place, and off again, the piece as it was.
    symbols = [chord.get("symbol") for chord in heard.get("chords", [])]
    check("ownReading.edit", symbols == ["E"] and unheard.get("chords") == [] and unheard.get("previous") == heard.get("state"), heard, started)
    started = time.perf_counter()
    selected = call("select", '{"bars": {"first": 1, "last": 2}}')
    check("select", "selection" in selected, selected, started)
    started = time.perf_counter()
    understood = call("understand")
    check("understand", "error" not in understood, understood, started)
    started = time.perf_counter()
    notation = call("notation", '{"title": "Für Elise"}')
    check("notation", "<mei" in notation.get("mei", ""), notation, started)
    started = time.perf_counter()
    playback = call("playback")
    check("playback", "error" not in playback, playback, started)
    started = time.perf_counter()
    saved = call("project.save", '{"now": "2026-11-04T12:00:00Z"}')
    check("project.save", saved.get("format") == "motiff-lab-project" and saved.get("version", 0) >= 12, saved, started)
    check_package(saved, check, lambda name, request, goes_on: take(library.ml_package(name.encode(), json.dumps(request).encode(), goes_on, None)))
    started = time.perf_counter()
    unknown = call("dance")
    check("error code", unknown.get("error") == "unknownCall", unknown, started)
    check("close", library.ml_close(piece) == 1 and library.ml_close(piece) == 0, {}, time.perf_counter())
    return 1 if failures else 0


def check_package(project: dict, check, call) -> None:
    """A package made of the piece, stopped once and then made whole, looked into and added (decision record 0051)."""
    with tempfile.TemporaryDirectory() as folder:
        piece, package, told = Path(folder) / "piece.json", Path(folder) / "package", []
        piece.write_text(json.dumps(project), encoding="utf-8")
        make = {"to": str(package), "app": "check", "pieces": [{"file": str(piece)}]}
        started = time.perf_counter()
        stopped = call("package.make", make, GOES_ON(lambda _, pieces, copied: 0))
        check("package, stopped", stopped.get("error") == "stopped", stopped, started)
        started = time.perf_counter()
        made = call("package.make", make, GOES_ON(lambda _, pieces, copied: told.append((pieces, copied)) or 1))
        check("package.make", len(made.get("pieces", [])) == 1 and told == [(1, 0)], made, started)
        started = time.perf_counter()
        seen = call("package.look", {"file": str(package)}, GOES_ON())
        check("package.look", seen == made, seen, started)
        started = time.perf_counter()
        added = call("package.add", {"file": str(package), "folder": folder}, GOES_ON())
        files = [Path(each.get("file", "")) for each in added.get("pieces", [])]
        check("package.add", len(files) == 1 and files[0].is_file(), added, started)


if __name__ == "__main__":
    sys.exit(main())
