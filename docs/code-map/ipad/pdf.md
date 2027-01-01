# Code map: iPad `Pdf/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `PdfContents`, `PdfMore`, `PdfNotesSwitch`, `PiecePartsSheet` (`.swift`) are gone with it. What is said of them
is history; the kept files' entries stand.

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Pdf`; the PDF piece's screen is
`Workspace/PolkaPiece/PolkaPdfScreen.swift` ([`polka-piece.md`](polka-piece.md), «A piece that is only a PDF»). The pen on the PDF's pages is `Workspace/PdfPen` and `Workspace/PdfStylus`, its strokes `Ink/PdfInk.swift`, drawn by `Ink/PdfInkPages.swift` (`PdfController.inkPages`). Switching PDF | Notes:
[`library.md`](library.md).

## Files

- `PdfController.swift`: `PdfController`, the PDF piece open: the
  pages read by PDFKit, the page under the bar (kept on the device, `pdf.page.<id>`), the bookmarks and strokes as
  music-core answered the last `document` call (`load`, `change`, `toggleBookmark`, `rename`, `remove`), drawn on the
  pages (`markPages`: only the pages marked or marked before; `markInk`: one page as the eraser moves; `shown`: the strokes as `PdfPen` has them, `attached`: a view made), `keepView` (where the pages are, `ViewStates`).
  `PageBookmarkEntry`.
- `PdfPagesView.swift`: `PdfPages` (the `UIViewRepresentable` that makes the pages' view and follows the pages in view),
  `BarPdfView` (PDFKit's view between the strips, v1.7 e-2: a page brought to rest `s-4` below the top strip, the place
  kept; no room above the first page any more), `PageRest` (its rules as numbers), `BookmarkTab` (a bookmarked page's tab).
  The pages lie on `paper` with no shadow, `PdfPages.margins` round them (PS-09); `away` and `touched`: a touch of a page
  and Escape while the panels are away.
- `PdfRests.swift`: `PdfRests`, where the pages of a view rest and are to rest; `PdfStart` (as they were left, or a line at its height:
  `PdfLineStand`) and `BarPdfView`'s part that opens there, tells the line in the middle of the view (`lineInMiddle`) and whether the
  pages were `moved` (#1352) or stand as the document begins (`atStart`, E-pdf-54).
- `PdfPrintedLines.swift` (which bars each printed line has, from music-core's `paper`) and `PdfStaves.swift` (where the lines lie on
  a page, read from its picture; `PdfPictures.lines`). Tests: `PdfPrintedLinesTests`, `PolkaPdfSameLineTests`.
- `PdfPaper.swift` (PS-14, PS-15; no touch goes deeper than the scroll view, `BarPdfView.hitTest`, and PDFKit's own holds are off, `takeHoldsOff`, E-pdf-53): the pages as paper; the touch itself is `BarPdfView.paper`, a `Platform/SheetTouch`. `BarPdfView`'s
  `divide` (`PdfDivider`: the hair line between two pages, on the white that joins them) and `takeLinksOff` (E-pdf-9).
- `PdfViewSettings.swift` (PD-06): `PdfViewSettings`, how every PDF shows on this iPad, apart from the notes' choices, and
  its owner `PdfViewModel`. `PdfAheadView.swift` (PD-11): the next page's top, the dashed line and the parts' names.
- `PdfPaging.swift` (v1.7 e-4): the pages turned by the notes' rules: `PdfTurn` (the rules as
  numbers), `BarPdfView`'s and `PdfController`'s parts ([`workspace-paging.md`](workspace-paging.md), «The PDF»).
- `PdfAhead.swift` (v1.7 e-5): `PdfAhead`, the half page ahead's rules and where the ink of a page lies.
  `PdfHalves.swift`: `PdfHalves`, the next pages' tops made ready off the main thread while a page is at rest, and
  `BarPdfView`'s part that shows one.
- `PdfPassing.swift` (behavior.md, part 10): `BarPdfView.way`, a `PdfWay`: a sheet turned passes (`leaf`), a half (`half`), a page by a part of itself
  (`ride`), one view through the other (`dissolve`); the pages are there at once, pictures of what was seen lie over them in a `PdfPassing`,
  `PdfRow` (pure) tells where. Test: `PdfPassingTests`.
- `PdfPair.swift`: `PdfPair`, the two pages one takes the place of beside a panel (`beside`), and whether a page was turned by hand (`cameBack` where the finger only touched).
- `PdfWhites.swift` (PD-13): `PdfWhites`, the white sides of the pages and how much larger a page shows without them beside a
  panel; `PdfPictures.whites` reads them once upright (`PolkaPdfSheet`), `BarPdfView.fitted` uses them, and
  `holdMiddle` keeps such a page in the middle.
- `PdfPictures.swift`: small pictures of the printed pages, drawn off the main thread and kept (`PolkaPdfAllPages`), and a page's as a
  data URL for the notes' page (`urls(ofPages:in:width:)`, PD-18).
- `PdfContents.swift`: the Contents' bookmarked pages (`PdfContents`, `PdfBookmarkRow`). `PdfMore.swift`: More,
  Sources and the Circle (from the bar, v1.11), Download the PDF. `PdfNotes.swift`: `PageMap`, `OtherView`, `Landing`; `PdfNotesSwitch.swift` (PDF | Notes).
- `PieceParts.swift`: «Пьесы в этом файле» as values and requests (`PartRows`, `PiecesLayer`, `PartsSplit`,
  `PieceFamily`). `PieceSplitter.swift`: `PieceSplitter`, the sheet's model, made from values (the rows, the family):
  «Предложить», «Подтвердить пьесы» and «Разделить на пьесы», which answers the pieces made and puts them on the
  collection's playlist in page order (`PlaylistsRecord.put`, in its `folder`); `PdfPartCopy`.
  `PiecePartsSheet.swift`: the sheet's views (its page steppers are `Platform/PageStepper`).

## The contract others may rely on

- `PdfController` (`load`, of a PDF piece or `beside` a piece's notes; `open(at:)`, the page or the line (`PdfStart`) the next view opens at; `turn`, `page`, `lastPage`, `pageCount`, `keepView`) and `PdfPages(document:shown:enlarged:controller:away:touched:)`:
  what `PolkaPdfSession` and its views use.
- A PDF loaded again (a page photographed again, `PhotoReadingPanel`) is shown in place of the old (`BarPdfView.show`).

## The state it owns

`BarPdfView`: the view as shown (`paging`, `enlarged`, written by `apply`) and the view's first page (`first`, by `showView`).
`PdfController`: the document, page, last page, page count, bookmarks, strokes, the problem
line, the family (written by the screen's `.task` and a split made). `PieceSplitter`: the rows, the playlist, the split
in progress (`making`, set before the collection is saved, so the button is off meanwhile), what was made. Rule (#675):
`PdfPages` writes none of the controller's published values while SwiftUI makes or updates it; the pen's attach and
the page in view (PDFKit's notifications) are told on the next turn of the main queue, as `ScoreWebView` shows a piece.

## Baseline entries that protect it

UX baseline: `VIEW-01`, `VIEW-02` (switching PDF | Notes). Quality ratchet: `PdfController.swift`'s Ink edges (the strokes and `InkInput`); `PiecePartsSheet.swift`'s to `FieldLook` went with it to Platform (v1.6 i-14).
