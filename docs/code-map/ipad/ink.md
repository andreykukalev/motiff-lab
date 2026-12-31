# Code map: iPad `Ink/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Ink`.

## Files

`InkGeometry`, `InkGesture`, `InkHover`, `InkInput`, `InkJournal`, `InkSteps`, `InkStray`, `InputRules`, `InteractionMode`, `LabelStep`, `LastStroke`, `LiveInkView`, `PdfInk`, `PdfInkPages`, `PenModel`, `PenState`,
`PenSteps`, `PenTools`, `PencilGestures`, `SheetStill`, `StylusHand` (`.swift`).

- `PenModel.swift` (S6, ADR 0031 section 3, v0.10 d-4): `PenModel`, the score's pen (a `PenHolder`, as `Workspace/PdfPen`
  is for a PDF's pages), and `PenScore`, what it needs of the score (`ScoreController`): the page as it is now, the piece,
  `changeMarks`, `penTurned`, the strokes' ids (`inkIds`) and a step shown before it goes (`showStep`). Tests: `MotiffLabTests/PenModelTests` (a fake score).

- `LastStroke.swift` (#1381): the stylus's last stroke and the step it came to, kept in the iPad's defaults for «О приложении».
  Written by `Workspace/ScoreStylus` alone, from what `PenModel.keep` answers; `isLost` is what the musician is told of.
- `InputRules.swift`: whose a touch is, the one place that decides it (kit ST-01): `writers` are the pointers that write (the
  stylus and a finger while the pencil's capsule draws and the notes or the pages are open for it, `Workspace/SheetStylus`; the stylus alone for a fill's or «Место»'s one movement; `writers(open:drawing:waits:pencilOnly:)`, asked through `PenHolder.writers`), every other pointer does what a finger
  does by the kit's one gesture table. `InkInput.swift` follows it with the pen's gesture (`InkGesture.swift`; a stroke ends at the
  view's edge; `lean`, the hand's), the scroll view's pan and pinch (let go while the stylus writes and for `stylus-palm` after, `SheetStill.swift`) and the
  stroke drawn live (`LiveInkView.swift`, the eraser's ring too); `InkStray.swift` hears for the same gesture a stroke that comes down on the sheet inside a bar button's near-touch zone
  (`PolkaCatchField.missed`), `InkHover.swift` shows where the stylus over the glass would write (the dot or the ring of `LiveInkView`);
  `PencilGestures.swift`: the Pencil's double tap and squeeze as the iPad's settings ask, with the tip and the barrel (`PencilPose`); `Platform/InkQueue.swift`: the
  ink's changes one after another, and a note's in words (`NoteDesk`). The fill of bars (#1303) is no tool: `PenState.filling` lies over the tool in hand for one movement, which
  `Workspace/StylusLead` leads on the page (`lead`, `what: "fill"`) in a `BarFill`: a `HighlightInk` (Platform) or taking it off. While the
  capsule's fill is on it lasts until another tool (`PenHolder.fingerOn`, `draw(with:)`, `stopDrawing`). «Место» (#1305) lies over both the same way for one movement: `PenState.placing`, `PenHolder.takePlace`.
- `StylusHand.swift`: what the hand did on the sheet in the half second before the stylus, put back as it comes (`did`), and
  whether a touch of the sheet is the palm's now (`rests`). Who acts on the sheet's touches asks it: `Workspace/PalmTouches`
  (the place, the scroll and the pinch), `PolkaPiece/PolkaPalm` (the cursor held), the piece's session (a tap) and tools (the paper).
- `InteractionMode.swift`: how the page answers a tap; 2.0's piece screen is always in `select`.
- `LabelStep.swift`: a labelled place's move as such a step (`PenModel.keep`, `exchangeLabels`).
- `InkSteps.swift`: `InkStep`, one step, and `InkHistory`, the steps for «назад» and «вперёд»; `fitting`, those a piece still
  shows. `InkJournal.swift`: the notes' steps on the iPad's disk while the piece is open, a line as each is made
  (`Application Support/InkSteps/notes.jsonl`; a PDF's, `pages.jsonl`), gone as another piece is opened (`forget`, from the library's `pieceLeft`), not as the piece opens again in its place; a
  piece that comes back from behind another writes its own there again (`goOn`). Tests: `InkJournalTests`, `SelectionHistoryTests`.
- `PenSteps.swift`: `PenSteps`, a pen's steps on one sheet: the history, its journal while the piece is open and who is told of each; what a step does to the marks is the pen's.
- `InkGeometry.swift`: `InkSplit`, the eraser's cut of a stroke on a PDF's page, at the ring's very edge, as `Scripts/score/eraser.ts` cuts on the notes.
- `PdfInk.swift`: `DocumentStroke`, a stroke on a PDF's page, `PageEraser`, a press of the eraser there. `PdfInkPages.swift`: the strokes over the pages: `PdfInkPages`, PDFKit's provider of
  the view over a page (`put`, the one way they change, E-pdf-61; `placed`: the pages show or stand otherwise), `PdfInkLook`, how a page's strokes look and are drawn (in `Pdf/PdfHalves`' pictures too, through `Platform/PdfOver`), and `PdfInkView`, tiles as
  sharp as the screen (E-stylus-64); never annotations, which PDFKit draws at one pixel a point. Test: `PdfMarksTests`.

## The contract others may rely on

`PenModel`: `keep` anchors a finished stroke on the page (`anchor`), keeps it (`ink.add`) as one step only once music-core took it, and answers how far it came (`LastStroke.Step`; `strokeShown` asks the page); `rub` sends
the eraser's points as it moves, with its ring's reach in the page's pixels (`rub`), and, when it lifts, saves the press as one step (`rubEnd`, `ink.add` for the
pieces left without drawing, then `ink.remove`); `undo` and `redo` go through `InkStep`; all of it in one queue
(`InkQueue`), whose end `keepLast` waits for before the piece's file is settled (`PieceWorkKeeping`). Setting `penOn` calls `PenScore.penTurned`, where the root applies the input rules. `fill`
(the bars the page says the stylus went over) ends `PenState.filling` and goes through the queue to `PenScore.fillBars`, which answers the change made
(`Recolouring`, Platform, by value): the step's `InkStep.colouring` in the one Pen history, which `undo` and `redo` send,
reversed or as it was, to `PenScore.recolour` before the step's ink, whose last call draws both, and which the journal keeps. The eraser takes no colour. A
change that changed nothing is no step
(`record`). `open` goes on with the steps a journal kept and `close` ends them; `strokes(on:)` and `erase` are of whole pages (`pagesInk`); `steps.stepped`
tells of each step made, taken back or done again, with its kind (`InkStep.Kind`). Who writes and scrolls (`InkInput`, `InputRules`) and where a point is on the
page stay the root's, which hands the points in in the page's pixels.

## The state it owns

- `PenModel`: the pen (`PenState`, kept on the device by `PenMemory`), `penOn` (whether the notes are open for writing now; written by `ScoreStylus`), `writers` (who writes there, from it, `fingerOn` and `PenState.waits`), the Pen's history
  (`PenSteps`, `canUndo`, `canRedo`; on the score its strokes and its colours), the eraser's points waiting and the ink queue.

## Baseline entries that protect it

UX baseline: `INK-01`. Quality ratchet: none.
