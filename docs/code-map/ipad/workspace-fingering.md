# Code map: iPad `Workspace/`, piano fingering and «Помощь в чтении»

Part of [`workspace.md`](workspace.md), beside [`workspace-guitar.md`](workspace-guitar.md). ADR 0039 with its note of
22 Dec 2026; «Помощь в чтении» (brief 4.5.7–4.5.9, 4.10.22, 4.10.23; canvas IN-28 to IN-31, B-93): the notes' names, the signs
explained, the fingering built around the musician's own
digits, and the pencil's tool for those digits. Free (on the device). Edge cases: `docs/ui-edge-cases.md` E-fingers-*
and E-reading-* (the 1.10 card's E-fingering-1 to 20 went with the old interface, ADR 0041). The panels:
[`polka-piece.md`](polka-piece.md).

## Swift

- `Platform/FingeringAnswer.swift`: `PlacedFact`, `FingeringAnswer` (`fingering.suggest`: ways with fingers, each with `key`, and facts; `unfingered`), `FingerPick`, `HandSize` (kept on
  this iPad, `motiff.hand`, «средняя» by default; no settings row). `PieceCore.fingeringSuggest`, `.readingAnchors`;
  `PieceCore.Call.fingeringSet`, `.fingeringRemove`, `.understand`.
- `Platform/ReadingAnchorsAnswer.swift`: `ReadingAnchorsAnswer` (`reading.anchors`).
- `FingeringModel.swift`: `FingeringModel`, the one owner of: the `passage` asked for
  (a place's span and notes or the whole piece, `Keeping`, semitones), the `suggestion` answered, the way chosen (`strategy`, kept for the piece), what takes a
  notehead's tap (`taking`: `.tool` over `.panel`, by `take(tool:)` and `show(panel:)`), the note `picked` for a digit, the tool's `digits` (the capsule's Undo). Pure rules:
  `request`, `ask`/`answered` (an older call left), `ways` (two at most, one where they draw the same), `way`, `shown` (the suggested digits drawn: the way's `key` points,
  never where the musician's own show), `close`, `pick`/`canPick`, `choose` (a `FingerChange`), `noteDigit`/`undoneDigit`.
- `ScoreFingering.swift`: `ScoreFingering` (the controller's `fingering`, a type of its own that holds the `model` and
  the score, weakly): `follow` (the help, its switch or the place changed: asks for the passage `wanted` now or closes) and `rendered` (the same after a render, for
  another key or other notes), `choose(way:)`, `take(tool:)`, `show(panel:)`, `notes` and `stepNote` (VoiceOver's «Нота»), `pick(note:)`,
  `choose(finger:)` and `undoDigit` (`Workspace/FingerChanges`; the suggestion shown is asked again after each), `sendNow` (`own`, `suggested`,
  `notes`, `picked`), `keeping`, `ownShown` (none in another key). The musician's own fingers stay the
  marks': `ScoreController.ownFingers` and `changeFingers` (`ScoreMarks.swift`, `FingerScore`: `fingering.remove`s then
  one `fingering.set`, the page told, the file saved; nothing engraved).
- `FingerNotes.swift`: `FingerNotes`, the piece's notes in order from music-core's roll answer, and `step`, the next
  or previous note that takes a digit.
- `ReadingHelpModel.swift`: `ReadingHelpModel`: the `help` in the notes (`ReadingHelp`: names, fingers, signs; one at a time, so
  `namesShown` and `fingersShown`; with the tools closed the one opened `recent`ly), `namesOn`, `namesAt` (the musician's place or the piece, `PolkaShownWhere`), `fingersOn`, `onlyAnchors`, the `signs` of the place (`Understanding.Sign`), their
  `pictures`, `chosenSign` (kept as the panel closes) and what is `framed`; nothing saved.
- `ScoreReading.swift`: `ScoreReading` (the controller's `reading`, a type of its own that holds the `model`):
  `follow` (holds the score and follows its chosen place, the fingers with it), `turn(to:)` (a panel opened or the tools closed: the names, the
  suggested digits and the frame drawn or taken away), `rendered`, `showFingers`, `showNames` (on, and `at:` which notes), `name(onlyAnchors:)`, `renamed`, `sendNow`
  (`reading.anchors` on the core's thread, then the page's `noteNames`), `readSigns` (`understand`, then the page's
  `signs` for the pictures), `chooseSign`, `took` (the page's `sign` event).
- Elsewhere: `MarksShelf.fingers` (the marks' "fingering"); `Workspace/FingerChanges.swift`, `FingerChanges`: the digits set one after another
  through `FingerScore` and taken back (`takeBack`), a `FingerChange` each, apart from the pen's steps; `MarksModel.fingeringShown`
  (the setting `layers.fingering`) (the page's layer "fingering": the musician's digits). `Engraver.engrave`, `OpenPiece` and
  `MovedPages` carry no fingers.

## The guitar's left-hand fingers (v1.10, spec item 10, ADR 0038 section 9)

`GuitarChoice.fingers` and `GuitarViewAnswer.Note.finger` stay as the guitar's data ([guitar](workspace-guitar.md));
their view went with the guitar's interface (ADR 0041 decision 5).

## The page

`Scripts/score/head-marks.ts` (pure: `placeHeadMarks`, where each digit or name stands from the score's geometry;
`nearestHead`, the note a touch means), `ipad-page/page-head-marks.ts` (`showHeadMarks` by layer, `showHeadPick`,
`placeOwnDigits` and `placeMarks` with the phrases' signs, from `layout` and as notes close), `head-mark-room.ts` (pure:
the app's marks clear of each other and of what is round them), `ipad-page/page-fingering.ts` (`fingering`; `fingerNoteAt`, half a
touch target round a notehead or its digit), `Scripts/score/sign-frames.ts` and `ipad-page/page-signs.ts` (`signs`,
`signFrame`), `ipad-page/page-reading.ts` (`noteNames`), `page-taps.ts` (`tapOnFinger`: `finger` posted, followed; `page-stylus.ts` `pressSign` for the stylus), `page-marks.ts` (layer `fingering`), `Web/score.css`
(`.head-mark.own`, `.suggested`, `.name`, `.head-pick`, `.sign-frame`).

## Rules not to break

- The piano's digits are never engraved: a layer over the notes, placed from geometry and from what is printed round them. Showing, setting
  or removing one engraves nothing.
- The musician's own digits are never changed by a suggestion and are drawn in their hand; the app's are printed small and grey, only at the way's points.
- A suggestion is never saved, nor made the musician's own as a whole: only a digit they choose, on the piece's own notes as written, changes their fingering.
- No row counts, rates or praises (brief 7.1 rule 19).

## Tests

`FingeringTests` (answer, request, ways, the way's points, a digit set in the panel and by the tool, the digits following the place, what the page is sent, no fingers
in the notation, marks, tap, hand), `FingerToolTests` (the capsule's Undo, «Нота»'s steps); the guitar's: `GuitarViewTests`; `PenModelTests` (Undo/Redo of fingers),
`MarksModelTests` (the layer); node `head-marks`, `head-mark-room`, `sign-frames`, `page-fingering`; music-core `ReadingAnchorsTests`,
`ReadingFacadeTests`, `FingeringFacadeTests`, `DrawnSignsTests`.
