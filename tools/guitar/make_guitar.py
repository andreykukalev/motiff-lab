"""Builds the playback guitar in src/shared/wwwroot/audio/guitar from MuseScore_General.sf3.

Usage:
    curl -O https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General.sf3
    python3 tools/guitar/make_guitar.py MuseScore_General.sf3

Needs ffmpeg with libvorbis decoding and libmp3lame. Takes the nine samples of the Steel String Guitar preset (bank 0,
preset 25, the FluidR3 samples) recorded from E2 to E5, renders each as the SoundFont plays it (from its start offset,
its sustain loop repeated, its volume decay), shortens it (5 s below G3, 4 s below G4, 3 s above) with a 1 s fade-out,
sets each to the loudness of the app's piano, and encodes it as 96 kbit/s MP3. Files are named by MIDI note number.
See README.md for the licence.
"""

import array
import json
import math
import pathlib
import statistics
import struct
import subprocess
import sys

PRESET = (0, 25)  # bank, preset: General MIDI's Acoustic Guitar (steel)
LOWEST, HIGHEST = 40, 83  # E2 to B5: the guitar's range up to the 19th fret
RATE = 44100
ATTACK_SECONDS = 0.5  # the stretch after the attack whose loudness is matched to the piano's
ONSET_THRESHOLD = 0.003  # the app's own (Instrument.onsetThreshold): where a sample's attack starts
ROOT = pathlib.Path(__file__).resolve().parents[2]
AUDIO = ROOT / "src" / "shared" / "wwwroot" / "audio"
OUT = AUDIO / "guitar"

# SoundFont 2.04 generator numbers.
START_OFFSET, DECAY, SUSTAIN, KEY_RANGE, INSTRUMENT, SAMPLE, COARSE, FINE = 0, 36, 37, 43, 41, 53, 51, 52


def signed(value: int) -> int:
    return value - 65536 if value >= 32768 else value


def chunks(data: bytes, start: int, end: int):
    while start < end:
        name, size = data[start:start + 4].decode("latin1"), struct.unpack_from("<I", data, start + 4)[0]
        yield name, start + 8, size
        start += 8 + size + (size & 1)


def records(data: bytes, where: tuple, size: int, layout: str) -> list:
    start, length = where
    return [struct.unpack_from(layout, data, start + i * size) for i in range(length // size)]


def zones(data: bytes):
    """The preset's instrument zones: each zone's generators, its instrument's global ones under them."""
    lists = {}
    for name, start, size in chunks(data, 12, len(data)):
        if name == "LIST":
            kind = data[start:start + 4].decode("latin1")
            for inner, at, length in chunks(data, start + 4, start + size):
                lists[(kind, inner)] = (at, length)
    pdta = {name: lists[("pdta", name)] for name in ("phdr", "pbag", "pgen", "inst", "ibag", "igen", "shdr")}
    phdr = records(data, pdta["phdr"], 38, "<20sHHHIII")
    pbag = records(data, pdta["pbag"], 4, "<HH")
    pgen = records(data, pdta["pgen"], 4, "<HH")
    inst = records(data, pdta["inst"], 22, "<20sH")
    ibag = records(data, pdta["ibag"], 4, "<HH")
    igen = records(data, pdta["igen"], 4, "<HH")
    shdr = records(data, pdta["shdr"], 46, "<20sIIIIIBbHH")
    smpl = lists[("sdta", "smpl")][0]

    preset = next(i for i, p in enumerate(phdr[:-1]) if (p[2], p[1]) == PRESET)
    for bag in range(phdr[preset][3], phdr[preset + 1][3]):
        for operator, amount in pgen[pbag[bag][0]:pbag[bag + 1][0]]:
            if operator != INSTRUMENT:
                continue
            common = {}
            for ib in range(inst[amount][1], inst[amount + 1][1]):
                gens = dict(igen[ibag[ib][0]:ibag[ib + 1][0]])
                if SAMPLE not in gens:
                    common = gens
                    continue
                header = shdr[gens[SAMPLE]]
                assert header[9] & 0x10, "an sf3 sample is Ogg Vorbis"
                yield {**common, **gens}, header, data[smpl + header[1]:smpl + header[2]]


def decode(audio: bytes, source: str = "pipe:0") -> array.array:
    pcm = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", source, "-f", "f32le", "-ac", "1", "-ar", str(RATE), "pipe:1"],
        input=audio, capture_output=True, check=True,
    ).stdout
    return array.array("f", pcm)


def attack_loudness(samples) -> float:
    """The root mean square of the stretch after the attack, where the app starts the sample."""
    peak = max(abs(x) for x in samples)
    onset = next(i for i, x in enumerate(samples) if abs(x) > peak * ONSET_THRESHOLD)
    stretch = samples[onset:onset + int(ATTACK_SECONDS * RATE)]
    return math.sqrt(sum(x * x for x in stretch) / len(stretch))


def piano_loudness() -> float:
    """The median attack loudness of the app's piano samples over the guitar's range."""
    manifest = json.loads((AUDIO / "piano" / "piano.json").read_text())
    return statistics.median(
        attack_loudness(decode(b"", str(AUDIO / "piano" / s["file"])))
        for s in manifest["samples"] if LOWEST <= s["pitch"] <= HIGHEST
    )


def seconds(pitch: int) -> float:
    return 5.0 if pitch < 55 else 4.0 if pitch < 67 else 3.0


def rendered(samples, gens: dict, header: tuple, length: float) -> list:
    """The sample as the SoundFont plays a held note: from its start offset, its loop repeated, its volume falling by the
    sustain attenuation over the decay time, with a 1 s fade-out at the end."""
    start, loop_start, loop_end = gens.get(START_OFFSET, 0), header[3], header[4]
    decay = 2 ** (signed(gens.get(DECAY, -12000)) / 1200)
    falls_db = gens.get(SUSTAIN, 0) / 10
    frames = int(length * RATE)
    out = []
    for t in range(frames):
        i = start + t
        if i >= loop_end:
            i = loop_start + (i - loop_start) % (loop_end - loop_start)
        level = 10 ** (-falls_db * min(1.0, t / RATE / decay) / 20)
        fade = min(1.0, (frames - t) / RATE)
        out.append(samples[i] * level * fade)
    return out


def main(source: pathlib.Path) -> None:
    target = piano_loudness()
    OUT.mkdir(parents=True, exist_ok=True)
    samples = []
    for gens, header, ogg in zones(source.read_bytes()):
        pitch = header[6]
        if not LOWEST <= pitch <= HIGHEST:
            continue
        sound = rendered(decode(ogg), gens, header, seconds(pitch))
        gain = target / attack_loudness(sound)
        assert max(abs(x) for x in sound) * gain < 1, f"sample {pitch} would clip"
        file = f"{pitch:03d}.mp3"
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
             "-c:a", "libmp3lame", "-b:a", "96k", str(OUT / file)],
            input=array.array("f", (x * gain for x in sound)).tobytes(), check=True,
        )
        tune = header[7] + signed(gens.get(FINE, 0)) + 100 * signed(gens.get(COARSE, 0))
        samples.append({"pitch": pitch, "file": file, "tuneCents": tune})

    manifest = {
        "name": "Steel String Guitar of MuseScore_General.sf3 0.2 (Motiff Lab cut)",
        "author": "Frank Wen (FluidR3), Michael Cowgill (FluidR3Mono), S. Christian Collins (MuseScore_General)",
        "license": "MIT",
        "licenseFile": "LICENSE.txt",
        "source": "https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/",
        "changes": "Bank 0 preset 25, the samples from E2 to E5; rendered with the preset's start offset, loop and volume "
        "decay, shortened with a 1 s fade-out, set to the piano's loudness, encoded as 96 kbit/s MP3. See "
        "tools/guitar/README.md.",
        "samples": sorted(samples, key=lambda s: s["pitch"]),
    }
    (OUT / "guitar.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"{len(samples)} samples written to {OUT}, at the piano's loudness {target:.4f}")


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
