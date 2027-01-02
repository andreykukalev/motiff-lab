# Code map: the falling notes (`src/shared/Scripts/roll`)

The panel «Падающие ноты» (brief 4.4.9; kit rules «Полосы на клавиатуре: ноты падают сверху на клавиши»; canvas IN-05 to IN-10):
the keyboard at the bottom, the pitches from left to right, the place's notes coming down onto their keys. The folder
keeps its old name, `roll`, as the facade's call and the page do. Until 2026-12-23 it was a horizontal piano roll.
Tests: `tests/shared/fall-*.test.mjs`, `falling-notes.test.mjs` (the whole view over the fake page of
`roll-fake-dom.mjs`), `roll-model.test.mjs`, `roll-rhythm.test.mjs`; the page as a whole in the page scenarios
`tests/contracts/page-scenarios/roll-*.json` (PLAY-02, ROLL-01), in Chromium and the app's WKWebView.

## Modules

- `falling-notes.ts`: `FallingNotes`, which puts the parts together: `load`, `showNames`, `setPassage` (a stretch after none opens the
  scale anew), `position`, `step`, and what the fingers ask (`LaneTarget`); it tells its host `drag`, `seek`, `paper`, `key`, `zoom`.
  Draws a frame only while something moves.
- `sound-line.ts`: `SoundLine`, the one owner of what stands at the line of the sound: the player's place (`fall-clock.ts`), the one the
  musician leads it to (`grab`, `lead`, `release`) or the one it glides to after a tap, or the line on the screen while the cursor is scrolled away (`look`, `away`), and the stretch that comes with it
  (`fall-stretch.ts`). The lanes make it (`FallingNotes.sound`) and the two hands' rhythm shares it.
- `fall-clock.ts`: `SoundClock`, the one owner of the sound's place between the player's words (about 30 a second):
  `hear`, `at`, `repeat` (the place goes over its end into its start and never back; outside the place, straight on).
- `fall-keys.ts`: `KeyLayout`, where each key stands across the view, and the range of white keys (`KeyRange`), whole octaves of them round the place's notes (`octavesFor`, `rangeFor`).
- `fall-zoom.ts`: `FallZoom`, the one owner of how much is in view: the number of bars, the range of keys, the
  steps of the buttons (`ZoomStep`), the two bars and five octaves of every opening (`open`), and what Swift is told (`ZoomReport`).
- `fall-scene.ts`: `fallScene`, pure (with `laneNear`, the lane a touch is on): the lanes and the bar lines of a moment, the next laps of the place over it; of a piece
  or a place that falls `once`, none. `courseOf`: what falls with the sound before, in or past a place. `placeNames`: where each note's name stands, inside its lane or on its right.
- `fall-stretch.ts`: `FallStretch`, the one owner of the stretch that falls: `course` with the sound at a tick, `place` for the zoom, `widens`, the whole
  piece's keys while the sound is outside the place.
- `fall-painter.ts`: `FallPainter`: three canvases, the keyboard with the key columns (drawn when the view's shape
  changes), the lanes (each frame), the marked keys with the line of the sound (when they change).
- `fall-input.ts`: `FallInput`: one finger leads the lanes or presses a key, two change the scale by the direction they
  spread in, a tap is handed to `FallingNotes`: on a lane it brings its note's start to the line, beside the lanes a short one
  (`../score/short-press.ts`) is the empty paper's (canvas BP-06).
- `fall-edit.ts` (B-31, 1.37): `LaneEditor`, the one owner of the edited notes: the note chosen, where a finger has led it, which notes a
  hand put (`written`: where each was written, null for one added); `LaneEdit` is what the app tells, `NoteAsked` what a drag asks. It never changes the notes: the
  answer comes back as a new payload. `fall-edit-touch.ts`: `EditTouch`, what of a touch goes to the chosen note (its body or its two ends; sideways another key, up
  and down another time, one of the two a drag) and what stays the lanes'; `fall-edit-painter.ts`: the rim of a note put by hand, the dashed place where it was
  written, the frame, the ends and the plate of the note led. `fall-glide.ts`: `ScaleGlide`, the scale going smoothly from one to another.
- `roll-model.ts`: `RollModel`, the notes and bars of music-core's packed payload (`PianoRollData.cs`), each note with its name (`NoteNames.cs`): `inRange`.
- `roll-palette.ts`: the kit's tokens read once per theme: `palette`, `measures`, written only by `readPalette`.
- `roll-rhythm.ts` (B-42; canvas IN-10): `RollRhythm`, the two hands' rhythm as one strip that runs from right to left under a line of
  the sound that stands, in the lanes' place: music-core's `rhythm.hands` laid out by `rhythm-layout.ts` (`rhythmScene`, `lineAt`, pure)
  with what sounded before (`rhythm-past.ts`, `RhythmPast`: the bars that led into a place, the times round since) on one canvas, as wide as `rhythm-zoom.ts` says (`RhythmZoom`, whole bars). A finger leads it as the lanes, a tap on a stroke posts `seek`, beside
  the strokes and on the hands' names `blank`.

The musician leading the lanes is the playhead dragged (`playback/playhead-drag.ts`: the grid, the place kept until the
player says it), but let go they stay where the finger left them, on no grid.

## iPad

- `Web/roll.js`: `window.roll` and the messages it posts, over `FallingNotes` and `RollRhythm`. The contract:
  `tests/contracts/roll-page.json`, checked against roll.js and `ZoomStep` by `tests/shared/roll-page-contract.test.mjs`
  and against Swift by `RollPageContractTests`.
- Swift's side: [`ipad/roll.md`](ipad/roll.md); the window: [`ipad/polka-piece.md`](ipad/polka-piece.md).

## Rules not to break

- No horizontal grid with a keyboard at its left anywhere, the note editing of B-31 (1.37) included: it is built on
  this view.
- The scale opens on two bars and five octaves and then changes only by the musician, but for a place whose notes need more octaves. The lanes
  never roll back at a repeat; the line of the sound never moves.
- The lanes show the place alone; nothing is selected on them, except the one note of a try being edited (`roll.edit`, B-31): only then a
  tap chooses a note instead of taking the sound to it.
