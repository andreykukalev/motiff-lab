# Code map: iPad `Workspace/`, «Ноты крупнее»

Part of [`workspace.md`](workspace.md), beside [`workspace-paging.md`](workspace-paging.md). v1.7 e-6, spec score-reading
§4.3, ADR 0036 section 3: on the Notes view the player makes the notes 10 % larger a step, from the A4 layout (100 %) to
200 %; above 100 % Verovio lays them out again with the A4 options on pages of the screen's room for its orientation.
Edge cases: `docs/ui-edge-cases.md` E-score-15 to 19 and 30.

## Swift

- The step: music-core's (`largerNotes`, `largerNotes.set`, project file 19), its one owner the project file.
  `Platform/PieceCore.swift` reads and sets it (`largerNotes`, `setLargerNotes`, and `largerNotesHere` on the core's
  thread), `Platform/PieceAnswers.swift` `LargerNotesAnswer` (step, percent, maxStep).
- `Platform/ScreenPage.swift`: the page the notes are laid out on, from the screen and its scene alone (E-score-15):
  `page(in:)` reads the scene's orientation (`isLandscape`), the interface's `room` (the strips by the screen's width,
  `PolkaPieceShelf.height(width:)` among them, and the margins, handed
  over once as the app starts: `PolkaPieceScreen.pageRoom`, `MotiffLabApp`) and the screen's safe area;
  `keepSafeArea(from:)`, its one writer (from `screenShaped` and `OpenPiece.open`), keeps the first measure from a
  window as tall as the screen, for each screen and orientation.
- `Platform/PageViewSettings.swift` `largerPage(in:)`: the page the larger notes go on in the view chosen, and how wide the
  A4 page stands there at 100 %, which the per cent is of (E-score-30, E-score-31).
- `Platform/Engraver.swift`: `larger(percent:on:evenBars:)`, the A4 options on that page;
  `engrave(…options:)` lays out with them. `Platform/OpenPiece.swift`: a piece opened at a step is engraved once, for
  the screen (`layout`, its options).
- `ScoreLargerNotes.swift`: `LargerNotesModel` (the controller's `largerNotes`): the step answered, the step `asked` and
  not answered yet (quick presses each count, E-score-18; `step` is `beginAsk`, the call, `took`: an earlier step's
  answer arriving after a later step's does not replace it), the layouts made by their options (`engraving`) or on the piece's own lines (`onLines`, `PieceLayout`) (4 kept; a failure kept
  until the notes change), `shown` (the one fact of pages laid out for the screen: the page told one page, `onScreenPages`),
  `takeLanding` (E-score-17). `ShownPages`. The controller's part: `chooseLargerNotes` (from the piece screen's «Ещё»,
  «Размер нот», `PolkaPieceMore`; saved to the file at once), `screenShaped` (as the room changes size), `layOutAgain` (from both and
  `ScorePaging.swift` `showPageView`, as another view counts the per cent from another size), `pagesToShow` (what `ScoreController.render` shows; a
  render asked only for a layout already shown is skipped, `scheduleRender(layoutOnly:)` in `ScoreRender.swift`).
- `Marks/Bookmarks.swift`: the Contents' pages read again for a new layout, each picture at its page's shape.

## The page

`Scripts/score/page-shape.ts` (DOM-free): `pageShape`, `pictureHeight`, `markPageShape`. `ipad-page/page-layout.ts`
`show({ screen })` marks the document (`data-screen`, `--page-ratio`); `Web/score.css` sizes every page by
`--page-ratio` and shows pages for the screen in one column in «Лентой», across the width upright; `page-navigation.ts` draws the Contents'
pictures at the pages' shape. The pencil's marks are kept against their bars and need nothing (`pencil-marks.ts`).

## Tests

`tests/ipad/MotiffLabTests/LargerNotesTests.swift` (every step larger than the last in every view on five iPads, the options, the room for both orientations and a narrow window, the
step and quick presses, the layouts kept and failed, the landing rule, notes shown over the piece, a real piece's
layout); node tests `page-shape` (the shape on the 170 % engraving, the document's marks, the pictures, score.css and how wide it shows an A4 page) and
`score-geometry` (a pencil mark, the band, a ring and the playhead at 170 %; a 385-bar piece at 200 %); core tests
`LargerNotesFormatTests`, `LargerNotesFacadeTests`; the baseline's `tests/ipad/Baseline/PageViewBaselineTests.swift`; the walk's `PolkaNotesSizeUITests`.
