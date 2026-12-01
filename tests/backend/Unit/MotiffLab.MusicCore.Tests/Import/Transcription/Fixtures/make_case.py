"""Reference recordings for the v1.8 measure of recording notes (README.md): a public-domain score played with rubato, a
tempo change and deliberate deviations, written as a performance MIDI and a truth file; rendered and heard after it.

usage: make_case.py <case> <score-dump.json> <outdir>
The score dump is the score as music-core imports it, written by the test RecordingScoreDump (MOTIFF_SCORE_DUMP): bars
[number, onset, end, numerator, denominator], notes [pitch, onset, length, velocity, track] in canonical ticks (480 a
quarter). Writes <case>.performance.mid and <case>.truth.json. Deterministic: a fixed seed for each case.
"""
import json, math, random, sys
import mido

TPQ = 480          # the performance MIDI: 480 ticks a quarter at 120 BPM, so 960 ticks a second
CASES = {
    # Für Elise (Beethoven), the Mutopia edition in src/shared/Playback/FurElise.musicxml: 3/8, a pickup, two repeats.
    "fur-elise": dict(
        quarter_bpm=66, seed=8,
        # played order: free intro, pickup and bars 1-7, the first repeat skipped (volta 1, bar 8, not played; straight to
        # volta 2, bar 9), the second repeat taken (10-23, again 10-22, volta 2 = 24), on to the end
        order=[0, *range(1, 8), 9, *range(10, 24), *range(10, 23), *range(24, 106)],
        tempo_change=(25, 37, 54),      # bars 25-37 at a quarter of 54, back to 66 at 38
        rit_before=[9, 24, 38],         # ritardando over the last 3 beats before these bars, and at the end
        fermata=None,
        intro=[(45, 0.30), (52, 0.62), (57, 1.05), (60, 1.40), (64, 1.95), (69, 2.35), (64, 2.95), (60, 3.30)],
        intro_end=3.80, gap_after_intro=1.10,
        changed=(4, 2),        # bar 4: the left hand two semitones higher (another chord)
        inserted=(6, 60, 61),  # bar 6: a note between the 16ths at 0 and 120 ticks, a semitone above the lower neighbour
        ornament=(13, 0),      # bar 13: a mordent on the melody note on the downbeat
        dotted=(25, 480, 660), # bar 25: the dotted 16th and 32nd at 480 and 660 played as two even 16ths (480, 600)
        pedal=True,
    ),
    # Amazing Grace (New Britain, public domain), the simplified two-hand setting in amazing-grace.musicxml: 3/4, a pickup.
    "amazing-grace": dict(
        quarter_bpm=72, seed=11,
        order=list(range(0, 17)),
        tempo_change=(9, 12, 60),      # bars 9-12 at a quarter of 60
        rit_before=[8, 13],
        fermata=(7, 2.0),
        intro=None, intro_end=0.0, gap_after_intro=0.8,
        changed=(3, 2),
        inserted=(5, 0, 480),
        ornament=(13, 0),
        dotted=(9, 0, 720),            # bar 9: the dotted quarter and eighth played as two quarters
        pedal=True,
    ),
    # Promenade (Mussorgsky), page 1 as the Copisteria reading in tests (Import/Scan/Fixtures): 5/4 and 6/4 bars, chords.
    "promenade": dict(
        quarter_bpm=84, seed=5,
        order=list(range(1, 19)),
        tempo_change=(11, 15, 100),
        rit_before=[],
        fermata=(9, 3.0),      # the last beat of bar 9 held three times as long
        intro=None, intro_end=0.0, gap_after_intro=0.8,
        changed=(6, -1),
        inserted=(3, 0, 240),
        ornament=(8, 0),
        dotted=None,
        pedal=False,
    ),
}


def main():
    case, dump_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
    c = CASES[case]
    rnd = random.Random(c["seed"])
    score = json.load(open(dump_path))
    bars = {b[0]: dict(n=b[0], on=b[1], end=b[2], num=b[3], den=b[4]) for b in score["bars"]}
    notes = score["notes"]

    # Played ticks: each played bar laid end to end; beats on the signature's denominator.
    beats = []  # (played tick, bar, beat index in bar)
    starts = []
    at = 0
    for b in c["order"]:
        bar = bars[b]
        starts.append(at)
        unit = 1920 // bar["den"]
        for k in range((bar["end"] - bar["on"]) // unit):
            beats.append((at + k * unit, b, k))
        at += bar["end"] - bar["on"]
    played_end = at

    # Seconds of each beat: the tempo (quarter a minute) with rubato, ritardandos, a tempo change and a fermata.
    times = []
    t = c["intro_end"] + c["gap_after_intro"] if c["intro"] else 0.6
    rit_index = set()
    for i, (tick, b, k) in enumerate(beats):
        if i + 1 < len(beats) and beats[i + 1][1] in c["rit_before"] and beats[i + 1][2] == 0:
            rit_index.update({i - 2, i - 1, i})
    for i, (tick, b, k) in enumerate(beats):
        times.append(t)
        unit = 1920 // bars[b]["den"]
        bpm = c["quarter_bpm"]
        lo, hi, changed_bpm = c["tempo_change"]
        if lo <= b <= hi:
            bpm = changed_bpm
        seconds = 60.0 / bpm * unit / 480
        seconds *= 1 + 0.07 * math.sin(2 * math.pi * i / 9.0) + 0.03 * math.sin(2 * math.pi * i / 4.3)
        if i in rit_index or i >= len(beats) - 3:
            seconds *= 1.35
        if c["fermata"] and b == c["fermata"][0] and (i + 1 == len(beats) or beats[i + 1][1] != b):
            seconds *= c["fermata"][1]
        t += seconds
    end_time = t

    def time_of(p):
        """Seconds of a played tick, by the beats (extrapolated past the last)."""
        lo, hi = 0, len(beats) - 1
        if p >= beats[-1][0]:
            span = end_time - times[-1]
            unit = (played_end - beats[-1][0])
            return times[-1] + (p - beats[-1][0]) / unit * span
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if beats[mid][0] <= p:
                lo = mid
            else:
                hi = mid - 1
        nxt_t = times[lo + 1] if lo + 1 < len(beats) else end_time
        nxt_p = beats[lo + 1][0] if lo + 1 < len(beats) else played_end
        return times[lo] + (p - beats[lo][0]) / (nxt_p - beats[lo][0]) * (nxt_t - times[lo])

    performed = []  # (onset s, end s, pitch, velocity)
    deviations = []
    for i, b in enumerate(c["order"]):
        bar = bars[b]
        inside = [n for n in notes if bar["on"] <= n[1] < bar["end"]]
        first_time = i == c["order"].index(b)
        for pitch, on, dur, vel, track in inside:
            p = starts[i] + on - bar["on"]
            onset, end = time_of(p), time_of(p + dur)
            jitter = rnd.uniform(-0.010, 0.010)
            low = pitch < 60
            velocity = max(30, min(110, (52 if low else 68) + rnd.randint(-8, 8)))
            if c["changed"] and b == c["changed"][0] and low and first_time:
                pitch += c["changed"][1]
                deviations.append(dict(kind="changedChord", at=round(onset + jitter, 4), pitch=pitch, bar=b))
            if c["dotted"] and b == c["dotted"][0] and first_time and on - bar["on"] in (c["dotted"][1], c["dotted"][2]) and not low:
                # two even values: the second starts halfway, both last half the pair
                half = (c["dotted"][2] - c["dotted"][1]) * 2 // 3
                pair_start = starts[i] + c["dotted"][1]
                if on - bar["on"] == c["dotted"][2]:
                    onset, end = time_of(pair_start + half), time_of(pair_start + 2 * half)
                    deviations.append(dict(kind="evenDotted", at=round(onset + jitter, 4), pitch=pitch, bar=b,
                                           firstAt=round(time_of(pair_start), 4),
                                           dottedQuarters=(c["dotted"][2] - c["dotted"][1]) / 480,
                                           evenQuarters=half / 480))
                else:
                    end = time_of(pair_start + half)
            if c["ornament"] and b == c["ornament"][0] and on - bar["on"] == c["ornament"][1] and not low and first_time:
                # a mordent: the note, its lower neighbour, the note again, 55 ms each
                o = onset + jitter
                performed.append((o, o + 0.05, pitch, velocity))
                performed.append((o + 0.055, o + 0.105, pitch - 1, velocity - 6))
                deviations.append(dict(kind="ornament", at=round(o + 0.055, 4), pitch=pitch - 1, bar=b))
                performed.append((o + 0.11, max(o + 0.2, end - 0.03), pitch, velocity))
                continue
            performed.append((onset + jitter, max(onset + jitter + 0.06, end - 0.03 + jitter / 2), pitch, velocity))
        if c["inserted"] and b == c["inserted"][0] and first_time:
            lo_tick, hi_tick = c["inserted"][1], c["inserted"][2]
            below = [n for n in inside if n[1] - bar["on"] == lo_tick]
            pitch = (max(n[0] for n in below) if below else 64) + 1
            o = time_of(starts[i] + (lo_tick + hi_tick) / 2) + 0.004
            performed.append((o, o + 0.12, pitch, 60))
            deviations.append(dict(kind="inserted", at=round(o, 4), pitch=pitch, bar=b))

    if c["intro"]:
        for pitch, at_s in c["intro"]:
            performed.append((at_s, c["intro_end"] + 0.4, pitch, 58))
        deviations.append(dict(kind="intro", **{"from": 0.0, "to": round(c["intro_end"] + 0.4, 4)}))
    for k in range(1, len(c["order"])):
        if c["order"][k] != c["order"][k - 1] + 1:
            deviations.append(dict(kind="jump", at=round(times[[j for j, x in enumerate(beats) if x[0] == starts[k]][0]], 4),
                                   fromBar=c["order"][k - 1], toBar=c["order"][k]))

    # The performance MIDI, with the pedal changed on every bar's downbeat when asked.
    mid = mido.MidiFile(ticks_per_beat=TPQ)
    tr = mido.MidiTrack()
    mid.tracks.append(tr)
    tr.append(mido.MetaMessage("set_tempo", tempo=500000, time=0))
    tr.append(mido.Message("program_change", program=0, time=0))
    events = []
    for on, off, pitch, vel in performed:
        events.append((round(on * 960), 1, mido.Message("note_on", note=pitch, velocity=vel)))
        events.append((round(off * 960), 0, mido.Message("note_off", note=pitch, velocity=0)))
    if c["pedal"]:
        downs = [times[j] for j, x in enumerate(beats) if x[2] == 0]
        for d, nxt in zip(downs, downs[1:] + [end_time]):
            events.append((round((d + 0.06) * 960), 2, mido.Message("control_change", control=64, value=100)))
            events.append((round((nxt - 0.02) * 960), 0, mido.Message("control_change", control=64, value=0)))
    last = 0
    for tick, _, msg in sorted(events, key=lambda e: (e[0], e[1])):
        tr.append(msg.copy(time=tick - last))
        last = tick
    mid.save(f"{out}/{case}.performance.mid")

    truth = dict(
        case=case,
        engine="Transkun 2.0.1",
        beats=[[round(times[j], 4), b, k, 1920 // bars[b]["den"]] for j, (_, b, k) in enumerate(beats)],
        end=round(end_time, 4),
        deviations=deviations,
    )
    json.dump(truth, open(f"{out}/{case}.truth.json", "w"), separators=(",", ":"))
    print(case, len(performed), "notes,", len(beats), "beats,", f"{end_time:.1f} s,", len(deviations), "deviations")


if __name__ == "__main__":
    main()
