# Code map: iPad `Workspace/`, piano fingering

Part of [`workspace.md`](workspace.md), beside [`workspace-guitar.md`](workspace-guitar.md). v1.10 fingering-ipad, ADR
0039, `product/specs/fingering.md` items 1–9: the player's digits on the page, the 1–5 pad, «Аппликатура» in the
selection's menu with its card, Insights «Как подобрана аппликатура», «Моя рука». Free (on the device). Edge cases:
`docs/ui-edge-cases.md` E-fingering-1 to 11.

## Swift

- `Platform/FingeringAnswer.swift`: `PlacedFact` (music-core's placed fact, the guitar's `GuitarViewAnswer.Fact` too),
  `FingeringAnswer` (`fingering.suggest`: ways with summary, fingers, facts; `differ`, `unfingered`, `basis`,
  `handsNote`), `FingerPick` (the facade's {noteId, finger}), `HandSize` («Моя рука», kept on this iPad, `motiff.hand`).
  `PieceCore.fingeringSuggest`; `PieceCore.Call.fingeringSet`, `.fingeringRemove`.
- `ScoreFingering.swift`: `FingeringModel` (the controller's `fingering`): the `passage` the card is open for (span,
  notes, `Keeping`: keeps, draft, shownOnly, otherKey, and the semitones), the `suggestion` (answer, way chosen, fingers
  `fixed`), `pad`, `asking`/`problem`; pure rules: `request`, `ask`/`answered` (an older call left), `choose`
  (a way; a pad's finger: `PadChoice.askAgain` in the passage, `.own(FingerChange)` elsewhere), `shown`/`differ` (the
  plum digits, not where the player's own show), `keep`, `close`; `factsShown` to Insights. The controller's part:
  `suggestFingering`, `chooseFingering`, `keepFingering`, `closeFingering`, `fingeringFollows` (the selection),
  `pickFinger`, `chooseOnPad`, `changeFingers` (`PenScore`: `fingering.remove`s then one `fingering.set` "fingers", the
  notes engraved again, the file saved), `sendFingeringNow` (after each render and the Pen), `fingersEngraved`,
  `handChanged`, `fingeringKeeping`, `ownFingersShown`, `semitonesShown` (0 until key-ipad's merges).
- `FingeringCard.swift`: `FingeringCard` (in `SelectionMenu` where the menu was: the ways with their lines, the honesty
  lines in plum, «Оставить» or the line why, «Убрать»), `FingerPad` (in `ScoreScreen.cardAtMark`, `DraftCardAtMark`).
- Elsewhere: `OpenPiece.fingers` and `Engraver.engrave(fingers:)` ("suggestedFingers"; `engraveScore` and
  `LargerNotesModel.engraving`); `MarksShelf.fingers` (the marks' "fingering"); `FingerChange` and `PenModel.recordFingers`
  (`Ink/InkGeometry.swift`, `InkStep.fingers`: the Pen's Undo and Redo); `MarksModel.fingeringHidden` (`LayersList`'s
  «Аппликатура», kept on the device, the page's layer "fingering"); `InsightsController.showFingering`
  (`Fact.fingeringLens`); `SettingsSheet` section `hand`; `SelectionMenu.offersFingering`.

## The page

`ipad-page/page-fingering.ts` (`fingering`: heads take a tap, `differ`; `fingerAt`, `fingerNoteAt`), `page-taps.ts`
(`finger` posted, followed), `page-marks.ts` (layer `fingering`), `Web/score.css` (`g.fing` graphite, `.suggested` plum,
`.fing-differ` underlined).

## Rules not to break

- The digits are the notation's (music-core's MEI), never drawn by the app; plum only for the suggestion shown.
- A suggestion is never saved: only «Оставить» and the pad on the piece's own notes as written change the player's
  fingering, each one step of the Pen's history.

## Tests

`FingeringTests` (answer, request, ways, keep, pad, marks, tap, menu, Insights, hand), `PenModelTests` (Undo/Redo of
fingers), `MarksModelTests` (the layer), node `page-fingering`.
