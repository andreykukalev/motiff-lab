# Transcription test fixtures

MIDI files written by the transcription engines (decision records 0014 and 0016), as the scan server returns them.

| File | What it is | Exercises |
| --- | --- | --- |
| `basic-pitch-melody.mid` | Basic Pitch 0.4.0's MIDI for a synthesised C E G C' G E C melody, half a second a note | Transcribed notes import and are marked detected |
| `transkun-fur-elise.mid` | Transkun 2.0.1's MIDI for Beethoven's Für Elise (public domain), synthesised with the FluidR3 GM soundfont from the Mutopia Project's public-domain MIDI file: 904 notes in 130 s, at the engine's 120 BPM and 4/4 | `BarGrid` finds 3/8, a quarter at 72 and the two-16th pickup |
| `transkun-fur-elise-played.mid` | Transkun 2.0.1's MIDI (CPU) for Für Elise as `src/shared/Playback/FurElise.musicxml` prints it (public domain), played from a performance written for the purpose: a quarter at 66 with rubato and ritardandos, bars 25–37 at 54, a free arpeggio before the pickup, the first repeat skipped and the second taken, bar 4's left hand two semitones higher, an inserted note in bar 6, a mordent in bar 13, bar 25's dotted 16th and 32nd played as even 16ths; synthesised with the FluidR3 GM soundfont, pedal on every bar, room noise and hum added | The measures of how a recording's notes are written (`RecordingMeasureTests`, v1.8 з-1) |
| `transkun-promenade-played.mid` | Transkun 2.0.1's MIDI for page 1 of Mussorgsky's Promenade (public domain) as `Import/Scan/Fixtures/copisteria-promenade-page-1.musicxml` reads it (5/4 and 6/4 bars), played the same way: a quarter at 84, bars 11–15 at 100, a fermata at the end of bar 9, bar 6's left hand a semitone lower, an inserted note in bar 3, a mordent in bar 8 | The same, with changing metres |
| `transkun-amazing-grace-played.mid` | Transkun 2.0.1's MIDI for `amazing-grace.musicxml` played the same way: a quarter at 72, bars 9–12 at 60, a fermata at the end of bar 7, bar 3's left hand two semitones higher, an inserted note in bar 5, bar 9's dotted quarter and eighth played as two quarters, a mordent in bar 13 | The same, in 3/4 with a pickup and a tempo the Notes state, so A0 and the truth grid are measured |
| `amazing-grace.musicxml` | Amazing Grace (the tune New Britain, 1829, public domain) in G, 3/4 with a quarter pickup, 16 bars: the melody as commonly sung, simplified, over a left hand of bass and two chords a bar written for these tests, ♩ = 76 | The print of the case above |
| `*-played.truth.json` | What was played: every beat of the print as `[second, bar, beat in bar, beat in canonical ticks]` in the order played (a repeat plays a bar number again), the end, and the deliberate deviations (`changedChord`, `inserted`, `ornament`: the note played and when; `evenDotted`: the pair's two onsets and both values; `intro`: free playing; `jump`: a repeat skipped or taken) | `RecordingTruth.Read` |

How the cases are measured: `RecordingMeasureTests` keeps today's numbers in `../Golden/recording-measures.txt`, a ratchet
like the quality baseline: a measure worse than recorded fails, one better fails too until the numbers are written again
with `MOTIFF_UPDATE_SNAPSHOTS=1`, and a line no longer measured fails even then. Of the ways of writing measured,
`a1-truth-grid` is an upper bound for A1: its bars and beats are laid from the exact beat map of the truth; `a1` is
з-3's frame found from the Notes (`Performance/RecordingFrame`, decision record 0037), whose notes count as in their bar
by their bar numbers in the Notes, its bars and beats only; `a2` is з-4's: the same frame with the rhythm of the Notes'
bars, as the app writes it (its even pair is judged where the rhythm writes it), and must be no worse than `a1` on any
measure; `a0-player` is the metre, tempo and
pickup a player enters, without Notes. A frame that starts with free playing writes it as bars outside the Notes and the
Notes' pickup as a short bar «0» after them, so its pickup is measured from that bar, not the first (v1.8 з-4: Für Elise's
free arpeggio, `a1` pickup 0 → 0.5).
Tuplets and 32nds are judged by their distance from the print's count (its count a bar times the bars written), not as
fewer is better: writing the Notes' triplets and 32nds as printed is not worse (v1.8 з-4, a deliberate change of the
definition; every other measure keeps its direction).
A measure made deliberately stricter cannot be written by `MOTIFF_UPDATE_SNAPSHOTS=1` (it reads as worse): its new value
is written into the golden by hand, with the reason in the pull request.

## Making a case again

Python 3.11+ with `mido`, `numpy`, `soundfile` and `transkun==2.0.1` (CPU torch and torchaudio of the same version),
FluidSynth and the FluidR3 GM soundfont (`apt-get install fluidsynth fluid-soundfont-gm`):

```bash
MOTIFF_SCORE_DUMP=$PWD/score.musicxml=score.json dotnet test tests/backend/Unit/MotiffLab.MusicCore.Tests --filter RecordingScoreDump
python make_case.py fur-elise score.json .            # fur-elise.performance.mid, fur-elise.truth.json
fluidsynth -ni -q -g 0.8 -r 44100 -F raw.wav /usr/share/sounds/sf2/FluidR3_GM.sf2 fur-elise.performance.mid
python noise.py raw.wav fur-elise.wav 3                # room noise and hum
transkun fur-elise.wav transkun-fur-elise-played.mid --device cpu
```

The performance and the truth are byte for byte the same each time; the engine's MIDI may differ with another torch.
Andrei's own recordings are measured by hand by `RealRecordingMeasures` (set `MOTIFF_PROJECT_FILES` to the project folder
and `MOTIFF_RECORDING_MEASURE_OUT` to the Markdown to write): his files never enter the repository.
