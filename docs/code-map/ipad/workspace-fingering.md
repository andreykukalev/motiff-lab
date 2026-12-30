# Code map: iPad `Workspace/`, piano fingering and «Помощь в чтении»

Part of [`workspace.md`](workspace.md), beside [`workspace-guitar.md`](workspace-guitar.md). ADR 0039 with its note of
22 Dec 2026; 2.0 stage 3 «Помощь в чтении и пальцы» (brief 4.5.7–4.5.9, 4.10.22, 4.10.23; canvas B-22, B-107, B-92,
O-01, B-93): the reference notes' names, the signs explained, the fingering hint built around the musician's own
digits, and the pencil's tool for those digits. Free (on the device). Edge cases: `docs/ui-edge-cases.md` E-fingers-*
and E-reading-* (the 1.10 card's E-fingering-1 to 20 went with the old interface, ADR 0041). The panels:
[`polka-piece.md`](polka-piece.md).

## Swift

- `Platform/FingeringAnswer.swift`: `PlacedFact`, `FingeringAnswer` (`fingering.suggest`: ways with summary, fingers
  with `key`, facts; `differ`, `unfingered`, `basis`, `handsNote`, `ownPhrases`), `FingerPick`, `HandSize` (kept on
  this iPad, `motiff.hand`, «средняя» by default; no settings row). `PieceCore.fingeringSuggest`, `.readingAnchors`;
  `PieceCore.Call.fingeringSet`, `.fingeringRemove`, `.understand`.
- `Platform/ReadingAnchorsAnswer.swift`: `ReadingAnchorsAnswer` (`reading.anchors`).
- `FingeringModel.swift`: `FingeringModel`, the one owner of: the `passage` asked for
  (span, notes, `Keeping`, semitones), the `suggestion` (answer, way chosen, fingers `fixed` = pinned), what takes a
  notehead's tap (`taking`: `.tool`, `.pinning`), the note `picked` for a digit, `asking`, `kept`, the tool's `digits` (the capsule's Undo). Pure rules:
  `request`, `ask`/`answered` (an older call left), `choose` (a way; a digit: `DigitChoice.askAgain` while pinning,
  `.own(FingerChange)` with the tool), `shown` (the suggested digits drawn: the way's `key` points and pinned fingers,
  never where the musician's own show), `ownInPassage` (O-01's line), `differ`, `keep`, `close`, `take`, `pick`/`canPick`,
  `noteKept`/`closeKept`, `noteDigit`/`undoneDigit`.
- `ScoreFingering.swift`: `ScoreFingering` (the controller's `fingering`, a type of its own that holds the `model` and
  the score, weakly): `suggest` (the chosen place), `choose(way:)`, `keep`, `undoKept` and `undoDigit` (`Workspace/FingerChanges`; the suggestion shown is asked again after each), `kept` (the screen's notice),
  `close`, `take` (the tool shows the marks' fingering layer), `notes` and `stepNote` (VoiceOver's «Нота»), `pick(note:)`, `choose(finger:)`, `sendNow` (after each render and each change: `own`, `suggested`,
  `differ`, `notes`, `picked`), `keeping`, `ownShown` (none in another key). The musician's own fingers stay the
  marks': `ScoreController.ownFingers` and `changeFingers` (`ScoreMarks.swift`, `PenScore`: `fingering.remove`s then
  one `fingering.set`, the page told, the file saved; nothing engraved).
- `FingerNotes.swift`: `FingerNotes`, the piece's notes in order from music-core's roll answer, and `step`, the next
  or previous note that takes a digit.
- `ReadingHelpModel.swift`: `ReadingHelpModel`: the `help` in the notes (`ReadingHelp`: names, fingers, signs; one at a time, so
  `namesShown` and `fingersShown`), `namesOn`, `onlyAnchors`, the `signs` of the place (`Understanding.Sign`), their
  `pictures`, `chosenSign` (kept as the panel closes) and what is `framed`; nothing saved.
- `ScoreReading.swift`: `ScoreReading` (the controller's `reading`, a type of its own that holds the `model`):
  `follow` (holds the score and follows its chosen place), `turn(to:)` (a panel opened or the tools closed: the names, the
  suggested digits and the frame drawn or taken away), `rendered`, `showNames`, `name(onlyAnchors:)`, `renamed`, `sendNow`
  (`reading.anchors` on the core's thread, then the page's `noteNames`), `readSigns` (`understand`, then the page's
  `signs` for the pictures), `chooseSign`, `took` (the page's `sign` event).
- Elsewhere: `MarksShelf.fingers` (the marks' "fingering"); `Workspace/FingerChanges.swift`, `FingerChanges`: the digits set one after another
  through `FingerScore` and taken back (`takeBack`), a `FingerChange` each, apart from the pen's steps; `MarksModel.fingeringHidden` and
  `fingeringShown` (the page's layer "fingering": the musician's digits). `Engraver.engrave`, `OpenPiece` and
  `MovedPages` carry no fingers.

## The guitar's left-hand fingers (v1.10, spec item 10, ADR 0038 section 9)

`GuitarChoice.fingers` and `GuitarViewAnswer.Note.finger` stay as the guitar's data ([guitar](workspace-guitar.md));
their view went with the guitar's interface (ADR 0041 decision 5).

## The page

`Scripts/score/head-marks.ts` (pure: `placeHeadMarks`, where each digit or name stands from the score's geometry;
`nearestHead`, the notehead a touch means), `ipad-page/page-head-marks.ts` (`showHeadMarks` by layer, `showHeadPick`,
`placeOwnDigits` and `placeMarks` with the phrases' signs, from `layout` and as notes close), `head-mark-room.ts` (pure:
the app's marks clear of each other and of what is round them), `ipad-page/page-fingering.ts` (`fingering`; `fingerNoteAt`, half a
touch target round a notehead), `Scripts/score/sign-frames.ts` and `ipad-page/page-signs.ts` (`signs`,
`signFrame`), `ipad-page/page-reading.ts` (`noteNames`), `page-taps.ts` (`finger` posted, followed), `page-marks.ts` (layer `fingering`), `Web/score.css`
(`.head-mark.own`, `.suggested`, `.name`, `[data-differ]`, `.head-pick`, `.sign-frame`).

## Rules not to break

- The piano's digits are never engraved: a layer over the notes, placed from geometry and from what is printed round them. Showing, keeping,
  pinning or removing one engraves nothing.
- The musician's own digits are never changed by a suggestion and are drawn in their hand; the app's are printed in
  its frame, only at the way's points.
- A suggestion is never saved: only «Оставить как свои» and the tool, on the piece's own notes as written, change the
  musician's fingering, each one step of the Pen's history.
- No row counts, rates or praises (brief 7.1 rule 19).

## Tests

`FingeringTests` (answer, request, ways, the way's points, keep, pinning, the tool, what the page is sent, no fingers
in the notation, marks, tap, hand), `FingerToolTests` (the capsule's Undo, «Нота»'s steps); the guitar's: `GuitarViewTests`; `PenModelTests` (Undo/Redo of fingers),
`MarksModelTests` (the layer); node `head-marks`, `head-mark-room`, `sign-frames`, `page-fingering`; music-core `ReadingAnchorsTests`,
`ReadingFacadeTests`, `FingeringFacadeTests`, `DrawnSignsTests`.
