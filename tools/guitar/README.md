# Playback guitar

The guitar that Motiff Lab plays a guitar version with (v1.9 з-1) lives in `src/shared/wwwroot/audio/guitar`: 9 MP3 samples (about 430 KB), `guitar.json`, which lists each sample's MIDI note and tuning correction, and `LICENSE.txt`, the licence and notices the samples carry. `make_guitar.py` rebuilds them from the source download.

It is a steel-string acoustic guitar, the kind Andrei plays (his answer of 2026-12-02); a nylon-string sound is a candidate for later (below).

## Source and licence

| | |
| --- | --- |
| Instrument | Steel String Guitar (bank 0, preset 25) of MuseScore_General.sf3 0.2, whose samples are FluidR3's |
| Authors | Frank Wen (FluidR3), Michael Cowgill (FluidR3Mono), S. Christian Collins (MuseScore_General) |
| Source | <https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/>, file `MuseScore_General.sf3` (39,900,972 bytes, SHA-256 `5b85b6c2c61d10b2b91cddd41efcce7b25cd31c8271d511c73afafbef20b6fa3`) |
| Licence | MIT, the text in `MuseScore_General_License.md` beside it |

Checked on 2026-12-02: `MuseScore_General_License.md` says "MuseScore_General.sf2 is shared under the MIT license as described in COPYING, as was FluidR3Mono and FluidR3 before it", and "The acknowledgements and copyright notices above must be included in any derivative work". `MuseScore_General_Sample_Sources.csv` names no other source for the Steel String Guitar, which by that licence file means it still uses FluidR3Mono's samples. Frank Wen released FluidR3 under MIT ("I hereby release Fluid under the MIT license") and built it "in part from samples found in the public domain ... and largely from recordings of my own". MIT allows use, copying, modification and distribution, commercial or not and bundled in an app, with no fee, as long as the copyright notices and the permission notice are included in all copies or substantial portions. It has no share-alike or non-commercial terms.

How Motiff Lab meets the terms:

- **Notices with the files.** `LICENSE.txt` beside the samples carries every acknowledgement and copyright notice of the source's licence file, word for word (those of instruments we do not use, the Temple Blocks and the Drumline Cymbals, too, as it asks for all of them in any derivative work), and the MIT permission notice; the app copies the whole folder, so the notice ships with the samples.
- **Credit next to the files.** `guitar.json` names the source, the authors, the licence and a summary of changes.

The samples are a recording of an instrument, not of any published music, so they raise no copyright question for the music players import.

## What the cut changes

The preset has ten samples, one every four or five semitones; the nine from E2 to E5 cover the guitar's range (E2 to B5), the notes above the highest shifted up from it. Each is rendered as the SoundFont plays a held note: from the preset's start offset (it skips 50 ms before the attack), its sustain loop repeated, its volume falling by the preset's decay. Each is then shortened (5 s below G3, 4 s below G4, 3 s above) with a 1 s fade-out, set to the loudness of the app's piano (the root mean square of the first 0.5 s after the attack, the median of the piano's samples from E2 to B5), and encoded as 96 kbit/s mono MP3. The playback engine, not the samples, shapes loudness by velocity and the release when a note ends.

## Rebuilding

```bash
curl -O https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General.sf3
python3 tools/guitar/make_guitar.py MuseScore_General.sf3
```

It needs Python 3 and `ffmpeg` with Vorbis decoding and `libmp3lame`; it reads the piano in `src/shared/wwwroot/audio/piano` for the loudness. The output is deterministic for a given ffmpeg version.

## Other sounds checked (2026-12-02)

| Sound | Licence | Verdict |
| --- | --- | --- |
| FreePats Spanish Classical Guitar 2019-06-18, nylon (<https://freepats.zenvoid.org/Guitar/acoustic-guitar.html>) | CC0 1.0 | The nylon candidate for later: public domain, no conditions |
| FreePats FSS Steel-String Acoustic Guitar 2020-05-21 (<https://freepats.zenvoid.org/Guitar/steel-acoustic-guitar.html>) | GPL 3 or later with the FreePats exception | Not taken: GPL samples bundled in an App Store app |
| GeneralUser GS 2.0.3 Steel Guitar (<https://github.com/mrbumpy409/GeneralUser-GS>) | Free use and redistribution, but the author "cannot be 100% sure where all of the samples originated" | Not taken: the samples' origin is uncertain |
| Versilian Community Sample Library (<https://github.com/sgossner/VCSL>) | CC0 | Has no guitar |
