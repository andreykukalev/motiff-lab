# Transkun on the iPad

The network that hears the notes of a recording on the iPad itself, with no network (1.34, #1453, decision record 0049). It lives in `src/ipad/App/MotiffLab/Import/RecordingNotes/Transkun` as two Core ML models, `TranskunNet.mlpackage` (30 MB) and `TranskunEdges.mlpackage` (1.7 MB), with the licence they carry, `Transkun-LICENSE.txt`, which ships in the app beside them. `convert.py` here makes them.

## Source and licence

| | |
| --- | --- |
| Model | Transkun V2, piano transcription with a neural semi-CRF |
| Author | Yujia Yan |
| Source | PyPI package [`transkun`](https://pypi.org/project/transkun/) 2.0.1 ([github.com/Yujia-Yan/Transkun](https://github.com/Yujia-Yan/Transkun)), its weights `pretrained/2.0.pt` (SHA-256 `50a80010effc2a59ffcd068a95cd2b29bd7f23a27a3515bc3ccd209c89a3d44c`) |
| Licence of the code and the weights | MIT, Copyright (c) 2021 Yujia Yan |
| Trained on | the MAESTRO dataset, licensed CC BY-NC-SA 4.0: no commercial use |

The only change is the conversion to Core ML with the weights in half precision.

## To decide before a release

**Andrei decides, before TestFlight, the App Store or any paid (Pro) use, whether these weights may ship.** Their author gives them under MIT, but they were trained on recordings whose licence forbids commercial use, and whether that binds the weights is not settled. Until then they are only in Andrei's own builds. To take them out: `RecordingNotesSources.current()` answers `nil`, and the two `.mlpackage` folders are deleted; every other part of the app works without them.

A release also needs the author's name and the licence where a player can read them: the interface 2.0 has no list of licences yet, and `Transkun-LICENSE.txt` is only a file inside the app.

## Rebuilding

```bash
python3 -m venv venv
venv/bin/pip install -r tools/transkun/requirements.txt
venv/bin/pip install --no-deps transkun==2.0.1
venv/bin/python tools/transkun/convert.py src/ipad/App/MotiffLab/Import/RecordingNotes/Transkun
```

Python 3.13; Linux will do, though Core ML runs a model only on a Mac. The script prints the learnt shapes of the spectrum's windows, which `TranskunSpectrum.swift` keeps. A change to the models or to what is done with their answers changes `TranskunSource.engine`, so that recordings heard before are heard again.

## Checked

On 2026-12-30 with eight pieces of the Saarland Music Data, a minute each (3,435 notes; the data is for measuring only and is not in the repository): the windows of 16 seconds joined as `HearingWindows` joins them found 3,326 notes within 50 ms and 9 that are not there; within a second of a seam 11 of 455 were missed, elsewhere 98 of 2,980. Silence, hiss, a mains hum and music 50 dB down gave no false notes. The app's spectrum, path and touch gave the package's own notes for two windows, all 371. The time a window takes on an iPad is `RecordingNotes.pace`, and is kept with each window in `Caches/RecordingNotes` ("seconds").
