# Code map: iPad `Workspace/`, another key

Part of [`workspace.md`](workspace.md), beside [`workspace-guitar.md`](workspace-guitar.md). v1.10 key-ipad, spec
«Другая тональность», ADR 0027 section 10: «Тональность» (in «Инструмент» in v1.10, on the bottom shelf since v1.13
plan item 1) shows and plays the piece's notes moved by a
number of semitones that music-core works out per call ("semitones", facade 17). Nothing is saved in the project. Edge
cases: `docs/ui-edge-cases.md` E-key-1 to 22.

## Swift

- `Platform/PieceChoice.swift`: `PieceChoice`, a choice of how a piece shows kept on this iPad by project id
  (`prefix` + id): `saved`, `keep`. `GuitarChoice` (`motiff.guitar.`) and `KeyChoice` (`motiff.key.`) are its two.
- `Platform/KeyChoice.swift`: `KeyChoice` (semitones, −12…12; `stepped`, `fields` adds "semitones" only when moved,
  `badge` «+3»/«−2»); `NotationKeyAnswer`, notation's "key" (original, shown, written, circle; `CircleKey.position`).
  `PieceCore.notationKey` asks it of bar 1.
- `ScoreKey.swift`: `KeyViewModel` (the controller's `keyModel`), the one owner: `choice`, `offered` (a project id: the
  piece's own notes, never a draft's view), `shown` (what every call sends), `answer`, `read`, `factsNote` (Insights' line, «ДНК»'s and the Reference's: `DnaScreen.keyNote`, `ReferenceSheet.keyNote`; the map itself is asked with
  `DnaMap.request`, never moved).
  Controller: `chooseKey` (refused while the roll's note editor is open; `notesShownChanged`, shared with the guitar, lays
  out again and turns the Pen off), `penRefusal` / `penRefused` (one rule for notes not written: guitar or key; used by
  `penTurned`), `noteEditRefusal` (`CheckScore`), `semitonesShown` (`FocusScore`: Expand's card, a version heard in focus; `chooseKey` engraves the card and reads the version again),
  `sendInkHiddenNow` (page `inkHidden` after each render). Workspace: `keyShown` (from the screen's reaction on
  `keyModel.shown`: `Player.semitones`, `RollController.semitones`, a way tried in Insights heard again,
  `InsightsController.trialHeardAgain`; `InsightsController.keyShown` reads the key for `{"of": "inPlace"}`), `saveInKey` (`SourcesController.saveInKey`,
  `drafts.newInKey`; `madeToast`, shared with «Сохранить для гитары»: `.draftMade`, whose Undo is `drafts.remove`,
  `DraftStepToast` closes the view).
- Pages: `pagesToShow` → `notesPages(semitones:)`; `LargerNotesModel` keeps layouts by options and semitones
  (`engraving`, `hasFailed`, `showing` counts a key change as a new layout so the render lands in place);
  `movedA4Pages`; `Engraver.engrave` / `engraveCard(semitones:)`; `GuitarViewModel.request(title:semitones:)`.
- `KeyButton.swift` (v1.13): `KeyButton`, the shelf's «Тональность» (the `keysig` icon and `KeyViewModel.words`, its
  width held at `widest`, plum by `DSItemStyle(moved:)`, `short` for a shelf short of room, `ml-shelf-key`), made by
  `ScoreScreenContent.shelfKey` (the piece's own notes, out of «Фокус») and `PdfScreen.notesKeyButton` (the PDF's shelf,
  a change opens the Notes); `KeyMenuItem`, its item in the shelf's «⋯»; `keyPopover`, «Тональность» under either.
  Where it stands is `Pill`'s (`fits` with `key`, `KeyRoom`: words, name, «⋯», before the tempo goes, E-key-18). Its
  words: `KeyViewModel.words`, `spoken`, `widest`, `originalName` and `KeyWords.say` (`ScoreKey.swift`, E-key-20).
- `KeyMenuRow.swift`: the popover's content (the key shown by name, «−½» «+½», the line, the circle of fifths on `CircleDrawing` with
  the Reference's short labels, `KeyViewModel.circle` from `reference.key` on piece 0: the original as its `PieceMark` in
  ink, the shown key cobalt, a tap through `CircleDrawing.picked` / `place(at:in:)`, the Reference's too; «Как написано»,
  «Сохранить в этой тональности»).
  `save` nil on the PDF. `InstrumentMenu.swift` holds no key since v1.13 (no row, no badge).
- PDF: `PdfScreen.notesInstrument`, `notesKey` opened by `OtherView.project`; `PdfScreenBar.instrumentButton` and
  `notesKeyButton` (on its shelf beside the metronome, E-key-19) keep the change and call `toNotes`.
- Guitar drafts in another key: `SourcesController.saveForGuitar(_:semitones:)`, `placeGuitarNoteFromPiece(…semitones:)`.

## The page

`ipad-page/page-ink-hidden.ts` `inkHidden` → `body[data-ink-hidden]` hides `#ink` and `#ahead .ink` (`Web/score.css`);
`data-guitar` hides the margin notes and highlights only.

## Tests

`tests/ipad/MotiffLabTests/KeyViewTests.swift` (kept per piece, the steps, the badge, the shelf's words, the requests, the answer decoded, a
real piece read and moved, the Pen and the note editor refused, the draft and its toast, concert mode's pages, the
recording as recorded, «ДНК» and the Reference in the written key); `PdfNotesTests` (the Notes'
project); `ShelfTests` (the key's place on the shelf); the walk's journey `instrument` (the key from the shelf, then
«Инструмент»); node `page-ink-hidden`, `page-guitar`; core `KeyFacadeTests`.
UX baseline: `KEY-01` to `KEY-06` (`Baseline/KeyBaselineTests`, over music-core on Für Elise in Russian).
