# Code map: iPad `Selection/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Selection`.

## Files

`Phrases`, `PlaceSelection`, `SelectionHistory`, `SelectionModel`, `SelectionTools` (`.swift`).

- `Phrases.swift`: `PiecePhrases`, the musician's own phrases (decision record 0043; a piece has none until they set
  them): its `PhraseUnit`s (number, name, bars, ticks, the bar and beat of the start, the parts «3а», «3б»), the
  `FormSection`s over them (`Platform/FormSection.swift`), what the project keeps (`state`, and `previous` after an
  edit: `PhraseState`, a step of Undo), the place stopped at (`remembered`) and the rest after the last boundary, which
  is no phrase (`unmarked`, with `pieceEnd`; nil once a boundary at the piece's end closes the last phrase), from `PhrasesAnswer` (the text of
  `phrases` and `phrases.edit` by `init?(answer:)`); `unit(selected:)`, the one rule of a selection that is a phrase
  exactly (its selectable span), `unit(at:)`, `unit(enclosing:)` («Вся фраза»); and `ScoreSelection`, built from
  `SelectionAnswer.Selection` only.
- `PlaceSelection.swift` (v0.6.2; Select's only way since v0.6.3): the one selection (span, hand, notes picked) and
  `ScoreController.selectNotes`. The page's rule is `Scripts/selection/selection-places.ts` (`../selection.md`).
- `SelectionHistory.swift`: the selection's Undo and Redo: one step a finished gesture, up to 50 for the piece.
  Also the phrases' edits' (`SelectionHistory<PhraseState>`: the state before and after each edit); `dropLast` takes a refused step away.
- `SelectionModel.swift` (S1, S3, ADR 0031 section 3): the selection's state and its own rules (the history's steps,
  the toast's and the hold hint's time), selecting and reading the phrases through music-core, and editing them
  (`editPhrases`, `stepPhrases`: `phrases.edit` and its `restore` with `expected`, `phraseSteps`; the selection
  untouched), and `neighbour`, where a shelf arrow goes (`phrases.neighbour`: the rule is music-core's). Tests:
  `MotiffLabTests/SelectionModelTests`.

## The page's messages and music-core

- `receivedPlace` (`chosen` with `places` → `chosenByPlace`, `picked`, `zoomSelection`); a refusal puts the band back
  and says `selection.tooLong` / `selection.noNotes` (`softlyRefused`). `ScoreController.select(request:...)` (music-core
  `select`); `selectSpan`, `selectRollSpan`, `RollController.sharePlaces` (span and tuplets between the views).
- `InputRules.page` tells the page who selects, and the stylus mode (`stylus`: the stylus in Select selects on the black
  playhead's line, E-shelf-5); the Pencil's «switch to previous»: `StylusRules.selectTurn`,
  `toolBeforeSelect`. Kept on the device: `SelectionSpanKept` (`ViewStates`, optional fields).
- music-core's `select` with `"picked": true` (the iPad only) takes one note or more; a pick a motif of single notes
  cannot hold (1, or over 32) is saved as no selection is (`Motif.Holds`), so no project file changes shape.

## The contract others may rely on

`menuDragHandle()` (`SelectionTools.swift`, with `MenuDrag`): a card in the selection menu that marks a handle is
dragged by it alone, the rest keeping its own gestures (the assistant's chat at the selection marks its head, so its
answer scrolls); a menu with no handle drags whole.

`SelectionModel`: `record` makes a step of the history (a clear or a replace shows the toast) and says its kind in
`changed` (17.12: nil for a selection that is no step of the player's, the resume point, Undo, Redo; set before the
selection, so the play range's readers read it with it: the notes' one cursor, `PolkaPieceSession`), `undo`, `redo` and
`revert` give the step whose selection the caller selects again, with the toast put away. `select` (music-core's
refusal back, nil once selected) and `loadPhrases` ask music-core and keep its answer. `ScoreController` (the composition root) calls them, then runs what follows (the
page, the play range, Expand), and clears the selection (`answered(nil)`) after leaving Expand. The views that show the selection or the phrases observe
the model themselves (S7b, S7c). The model's
state is set only through its methods. What stays in the root, and the step that removes it (S7): [ADR 0031](../../architecture/adr/0031-ipad-score-modules.md), the
notes of 2026-11-18.

## The state it owns

`SelectionModel`: the selection, its history (`steps`, kept for the piece in `SelectionHistories`), the toast, the
hold hint, the menu's place and the piece's phrases (`phrases`). Whether their marks show is `MarksModel`'s.

## Baseline entries that protect it

UX baseline: `SEL-01` to `SEL-04`. Quality ratchet: none.
