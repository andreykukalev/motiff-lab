# Code map: iPad `Workspace/`, piano fingering

Part of [`workspace.md`](workspace.md), beside [`workspace-guitar.md`](workspace-guitar.md). v1.10 fingering-ipad, ADR
0039, `product/specs/fingering.md` items 1–9: the player's digits on the page, the 1–5 pad, «Аппликатура» in the
selection's menu with its card, Insights «Как подобрана аппликатура», «Моя рука». Free (on the device). Edge cases:
`docs/ui-edge-cases.md` E-fingering-1 to 20. The 2.0 cutover deleted its card, pad and menu items (ADR 0041); the model
and the page's part stay for the stage that shows them.

## Swift

- `Platform/FingeringAnswer.swift`: `PlacedFact` (music-core's placed fact, the guitar's `GuitarViewAnswer.Fact` too),
  `FingeringAnswer` (`fingering.suggest`: ways with summary, fingers, facts; `differ`, `unfingered`, `basis`,
  `handsNote`), `FingerPick` (the facade's {noteId, finger}), `HandSize` («Моя рука», kept on this iPad, `motiff.hand`).
  `PieceCore.fingeringSuggest`; `PieceCore.Call.fingeringSet`, `.fingeringRemove`.
- `ScoreFingering.swift`: `FingeringModel` (the controller's `fingering`): the `passage` the card is open for (span,
  notes, `Keeping`: keeps, draft, shownOnly, otherKey, and the semitones), the `suggestion` (answer, way chosen, fingers
  `fixed`), `pad`, `asking`/`problem`; pure rules: `request`, `ask`/`answered` (an older call left), `choose`
  (a way; a pad's finger: `PadChoice.askAgain` in the passage, `.own(FingerChange)` on the player's own finger and elsewhere), `shown`/`differ` (the
  plum digits, not where the player's own show), `keep`, `close`, `kept`/`showKept`/`closeKept` (the toast after
  «Оставить»); `factsShown` to Insights. The controller's part: `suggestFingering`, `showFingers` (only the layout shown
  engraved with the suggestion's fingers, through `LargerNotesModel.engraving`; nothing when the pages shown carry the
  same, `LargerNotesModel.shownFingers`; not drawn once `notesEngravings` moved on), `chooseFingering`,
  `keepFingering`, `undoKeptFingering` (`PenModel.undo(fingers:)`), `closeFingering`, `fingeringFollows` (the selection),
  `pickFinger`, `chooseOnPad`, `changeFingers` (`PenScore`: `fingering.remove`s then one `fingering.set` "fingers", the
  notes engraved again, the file saved), `sendFingeringNow` (after each render and the Pen), `fingersEngraved`,
  `handChanged`, `fingeringKeeping`, `ownFingersShown` (none in another key); the key shown is `semitonesShown` (`ScoreKey.swift`).
- Elsewhere: `OpenPiece.fingers`, `OpenPiece.engraved` and `Engraver.engrave(fingers:)` ("suggestedFingers";
  `engraveScore` and `LargerNotesModel.engraving`, whose layouts are kept by `made`: options, semitones and fingers; one notation request carries "semitones" and "suggestedFingers"); `MarksShelf.fingers` (the marks' "fingering"); `FingerChange` and `PenModel.setFingers` (made in the queue against `PenScore.ownFingers`, as `colour`)
  (`Ink/InkGeometry.swift`, `InkStep.fingers`: the Pen's Undo and Redo); `MarksModel.fingeringHidden` (kept on the
  device) and `fingeringShown` (not with `allMarksHidden`: the page's layer "fingering"); `InsightsController.showFingering`
  (`Fact.fingeringLens`).

## The guitar's left-hand fingers (v1.10, spec item 10, ADR 0038 section 9)

`GuitarChoice.fingers` and `GuitarViewAnswer.Note.finger` stay as the guitar's data ([guitar](workspace-guitar.md));
their view went with the guitar's interface (ADR 0041 decision 5).

## The page

`ipad-page/page-fingering.ts` (`fingering`: heads take a tap, `differ`; `fingerAt`, `fingerNoteAt`), `page-taps.ts`
(`finger` posted, followed), `page-marks.ts` (layer `fingering`), `Web/score.css` (`g.fing` graphite, `.suggested` plum,
`.fing-differ` underlined).

## Rules not to break

- The digits are the notation's (music-core's MEI), never drawn by the app; plum only for the suggestion shown.
- A suggestion is never saved: only «Оставить» and the pad on the piece's own notes as written change the player's
  fingering, each one step of the Pen's history.

## Tests

`FingeringTests` (answer, request, ways, keep, the toast, layouts kept, pad, marks, tap, menu, Insights, hand);
the guitar's: `GuitarViewTests` (kept, free, request); `PenModelTests` (Undo/Redo of fingers, the toast's Undo), `MarksModelTests` (the layer, with «Скрыть все пометки»), node
`page-fingering`.
