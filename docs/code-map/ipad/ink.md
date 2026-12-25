# Code map: iPad `Ink/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Ink`.

## Files

`InkGeometry`, `InkInput`, `InputRules`, `InteractionMode`, `PdfInk`, `PenModel`, `PenPalette`, `PenState`,
`PenTools`, `PencilGestures`, `StylusHand` (`.swift`).

- `PenModel.swift` (S6, ADR 0031 section 3, v0.10 d-4): `PenModel`, the score's pen (a `PenHolder`, as `PdfController`
  is for a PDF's pages), and `PenScore`, what it needs of the score (`ScoreController`): the page as it is now, the piece,
  `changeMarks` and `penTurned`. Tests: `MotiffLabTests/PenModelTests` (a fake score).

- `InputRules.swift`: whose a touch is, the one place that decides it (kit ST-01): `writers` are the pointers that write (the
  stylus where the notes are open for it, `Workspace/ScoreStylus`; no finger until #1135), every other pointer does what a finger
  does by the kit's one gesture table. `InkInput.swift` follows it with the pen's gesture (`InkGesture`; a stroke ends at the
  view's edge), the scroll view's pan and pinch (let go while the stylus writes and for `stylus-palm` after, `hold`) and the
  stroke drawn live; `PencilGestures.swift`: the Pencil's double tap and squeeze as the iPad's settings ask; `InkQueue.swift`: the
  ink's changes one after another. With the colour bars (finding 31: `ActiveTool.colour`, `PenState.colouring` in a
  `HighlightInk` (Platform)) the pointer that writes colours through the page (`InputRules.colours`, the page's `input.colour`)
  and the pen's gesture takes none (`InputRules.inks`); a PDF's pages leave them for the tool before
  (`PenState.leaveColourBars` in `PdfInk.attach`). A finger's touch within `handleReach` of a handle of the place or of the cursor
  (`reaches`, `reaches(grips:)`: the line anywhere down it, v1.11) is the handle's; the stylus writes there.
- `StylusHand.swift`: what the hand did on the sheet in the half second before the stylus, put back as it comes (`did`), and
  whether a touch of the sheet is the palm's now (`rests`). Who acts on the sheet's touches asks it: `Workspace/PalmTouches`
  (the place, the scroll and the pinch), `PolkaPiece/PolkaPalm` (the cursor held), the piece's session (a tap) and tools (the paper).
- `InteractionMode.swift`: how the page answers a tap; 2.0's piece screen is always in `select`.
- `InkGeometry.swift`: `InkSplit`, the eraser's cut of a stroke, as `Scripts/score/pencil-marks.ts` does it.

## The contract others may rely on

`PenModel`: `keep` anchors a finished stroke on the page (`anchor`) and keeps it (`ink.add`) as one step; `rub` sends
the eraser's points as it moves (`rub`) and, when it lifts, saves the press as one step (`rubEnd`, `ink.add` for the
pieces left without drawing, then `ink.remove`); `undo` and `redo` go through `InkStep`; all of it in one queue
(`InkQueue`), whose end `keepLast` waits for before the piece's file is settled (`PieceWorkKeeping`). Setting `penOn` calls `PenScore.penTurned`, where the root applies the input rules. A change of `PenState.colouring` calls `PenScore.colouringChanged`; `colour`
(a passage the page coloured) and the eraser's `uncoloured` go through the queue to `PenScore.colourBars` and
`uncolourBars`, which answer the change made (`Recolouring`, Platform, by value). Since v1.4 (i-5, answer 4 (a)) it is
the step's `InkStep.colouring` in the one Pen history: a passage coloured is a step, the colour a press of the eraser
took is part of that press's step, and `undo` and `redo` send it, reversed or as it was, to `PenScore.recolour`
before the step's ink, whose last call draws both, so the step is drawn once, as the press itself is (r-1: the colour it
took first, `uncolourBars(draws: false)` when it cut ink); a change that changed nothing is no step
(`record`). Who writes and scrolls (`InkInput`, `InputRules`) and where a point is on the
page stay the root's, which hands the points in in the page's pixels.

## The state it owns

- `PenModel`: the pen (`PenState`, kept on the device by `PenMemory`), `penOn` (whether the stylus writes on the notes now; written by `ScoreStylus`), the Pen's history
  (`InkHistory`, `canUndo`, `canRedo`; on the score its strokes and its colours), the eraser's points waiting and the ink queue.

## Baseline entries that protect it

UX baseline: `INK-01`. Quality ratchet: none.
