# Code map: iPad `Workspace/`, the lines the notes stand on

Part of [`workspace.md`](workspace.md), beside [`workspace-paging.md`](workspace-paging.md). Build 1.28, decision record
0047, brief 4.2.7: a piece keeps the first bar of each of its lines and pages in its file, so nothing but the musician's
choice moves a bar. «Тактов в строке» and «Ровные | Плотные» in «Ещё» (canvas NE-31) are that choice.
Edge cases: `docs/ui-edge-cases.md` E-lines-1 to 18.

## Laying out (`Platform/`)

- The lines and the choice are music-core's (`lines`, `lines.set`, `lines.numbers`), their one owner the project file;
  `PieceCore.swift` reads and sets them (`…Here` on the core's thread), `LinesAnswer.swift` the answers.
- `PieceLines.swift` `PieceLayout`: lays a piece out on its lines (`engrave`, by `Engraver.engrave`), those of a piece with
  none written into it first; the size of before 1.28 made a number of bars (`countedLines`, once); `numbers`, which
  numbers of bars the notes leave room for.
- `PieceSheet.swift`: the page for the lines, its width and height, how far apart its lines stand and how even its bars can
  be (`evenness`, a step at a time); `LineWidths`, the widths the choice is made by.
- `BarWidths.swift`: how wide each bar is by itself and how narrow it can be with no notehead or accidental touching the
  next, read from the notes laid out as one line (`Engraver.strip`); kept for the last notes measured. `EngravedStaff.swift`
  reads the staves, heads and accidentals out of Verovio's SVG.
- `FormerView.swift`: the device's «Плотность» and «Целиком» upright of before 1.28, kept once as the app starts
  (`MotiffLabApp`), for the pieces of then (`OpenPiece.open`): how even their bars are, and how wide the page of their larger
  notes stood.
- `Engraver.a4(evenness:changed:)`: the options, between Verovio's spacing by the notes and the one by their length.

## The choice (`Workspace/`)

- `PieceLinesModel.swift`: `PieceLinesModel` (the controller's `lines`): the answer and the numbers, read as «Ещё» opens,
  `choose` (a `LinesChoice`, or `LinesAnswer.Spacing`).
- `PolkaPiece/PolkaLinesChoice.swift`: the two rows and what the list holds (`options`, pure), over
  `Platform/Polka/PolkaList.swift` (the kit's drop-down list: `PolkaListButton`, `PolkaList`, drawn over the popover by
  `polkaListHost`, a touch outside closing it alone). `PolkaPieceReading.swift` `choose`: the notes laid out again with the
  line worked on, else the bar at the top, in its place, the former ones seen until they go there (`ScoreRender.swift` `render(at:)`, the page's
  `arriveLines`); `KeptPlace.swift`: choices one after another made in turn,
  the last laid out, all of them coming back to the place of before the first.
- `PaperLines.swift`: «Как в PDF» for notes read before their lines were kept: the piece's PDF read again by `PdfReader` for
  them alone (`lines.read`), as it is chosen (`PieceLinesModel.paperIsRead`); `PolkaLibrary/PolkaLibraryLinesUnread.swift`
  says in the piece's details that they could not be read (canvas B-61; `LinesAnswer.read`, of the open piece or its file).
- `MovedPages.swift` (`KeyViewModel.pages`): the pages of other keys, 4 kept, until the notes or their lines change.

## The page

`Scripts/score/page-shape.ts` (DOM-free): `pageShape`, `pictureHeight`, `markPageShape`. `ipad-page/page-layout.ts` `show`
sets `--page-ratio` by the pages shown and `Web/score.css` sizes every page by it, so a sheet for fewer bars shows larger
notes with no zoom. The pencil's marks are kept against their bars and need nothing (`pencil-marks.ts`).

## Tests

`PieceLinesTests` (the lines kept, the sheets), `BarsInLineTests` (the numbers, the spacing, the former size and view, the
place kept, the list), `PaperLinesTests`, the baseline's `PageViewBaselineTests` (VIEW-16), the walk's `PolkaBarsInLineUITests`; node tests `page-shape`,
`score-geometry` (marks, the band, a ring and the playhead on other lines), `broken-lines`; core tests `LinesFacadeTests`,
`LargerNotesFacadeTests` and `LargerNotesFormatTests` (the former size, only read).
