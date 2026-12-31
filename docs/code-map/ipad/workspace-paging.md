# Code map: iPad `Workspace/`, «Вид страницы» and paging

Part of [`workspace.md`](workspace.md). v1.7 e-3 (the notes), e-4 (the PDF), ADR 0036 section 3, spec score-reading §4:
«По страницам» (one view at a time, the default) or «Лентой» (the continuous document as before), and the size for each
screen shape, one choice for both views. The lines the notes stand on, the same in every view:
[`workspace-lines.md`](workspace-lines.md); the half page ahead and following the music (e-5):
[`workspace-paging-ahead.md`](workspace-paging-ahead.md). The notes' rules are pure in `Scripts/score/page-turn.ts`
([`../score.md`](../score.md), «Turning the pages»); the PDF's, the same rules for PDFKit, in `Pdf/PdfPaging.swift`.

## Swift

- `Platform/PageViewSettings.swift` ([`platform.md`](platform.md)): what the player chose, kept on this iPad, its one
  owner `PageViewModel.shared`, chosen in the piece screen's «Ещё» («Как идут страницы», `PolkaPieceMore`); `Shown` is the view for one screen shape (a window wider than tall is landscape), «Две рядом» one page beside a panel (`beside`, told by `PolkaPieceFrame`).
- `Platform/PageTurnInput.swift`, what turns the pages on both views: `PageTurnKey` (arrows, Page Up / Down, pedals; one
  per view, `pageKeys`: whether they turn, `commands` first and ahead of the system's scrolling, the view's own by the
  same keys dropped, none while a field is typed in, and `press`) and `PageTurnGestures`:
  with `swipes` (the PDF; on the notes a finger moves the row itself, v1.7.1) the swipes, by the pointers and fingers of
  the scroll view's pan (`follow`), none where the view `refuses` the touch; two fingers tapped twice restore the size.
  A flick shorter than UIKit's swipe turns too (`flicked`, told by `SheetTouch`).
  No tap turns: a PDF's page is paper (PS-14), and so is the notes' edge.
- `ScorePaging.swift`, `ScoreController`'s part: `showPageView` (the page is told the view now and after every render,
  `sendPageViewNow`), `focusPage` (the web view takes the keys while it `takesKeys`: nothing typed in, and the notes not `covered` by
  another screen of the piece; `coverChanged` gives the keys up once and takes them back), `turn`, `restoreSize`,
  `holdPinchWhilePlaying`, `turnsNow` (no turn from Swift while a stroke is written, `InkInput.down`, or while covered). `TurningWebView`,
  the controller's web view, which takes the page-turn keys, and Esc and Cmd+. while in concert mode (`leaves`, `left`; Cmd-Z and Shift-Cmd-Z and the iPad's
  undo gesture go to `steps`, `Platform/StepsUndo.swift`, whose keeper is `ScoreStylus`:
  the controller's `leaving`, the piece screen's: sight-reading, else the panels put away). The controller's `pageTurns` (`ScoreTouches`) only restore the size: a
  finger moves the notes' row of pages itself (the web view's scroll, its direction locked in «По страницам»).
- The pinch's one writer is `InkInput` (`pinchHeld` with a stroke's hold, [`ink.md`](ink.md)); held, each position the
  music reports holds it again, should WebKit have let it go.

## The PDF (v1.7 e-4)

- `Pdf/PdfPaging.swift`: `PdfTurn`, the rules as numbers (PDFKit's layout for the view, `perView`, `viewStart`,
  `turnedTo`, `viewPages`, two side by side as PDFKit's pairs from page 1 or as a book from page 2, `within` for «По
  ширине», `widthFit` for «По ширине» read from PDFKit's own whole fit, a page `shown` as turned); the copies of page-turn.ts's rules are kept equal by one
  case table, `tests/contracts/page-turn.json` (node test `page-turn`, `PdfPagingTests`). `BarPdfView`'s part: `apply` (two pages
  come back after the one that took their place, unless the musician turned a page: `PdfPair`)
  (the view for the shape, the page in view kept), `showView`, `fit` (in `layoutSubviews`, once the view has its size),
  `fitted`, `turn` (measured from where the page rests, `restOffset`), `restoreSize`, `zoomed`, `pagesShown` (the bar's
  pages), `focusPages`; `PdfController`'s: `turn` (none while a stroke is written), `attachTurns`
  (its `pageTurns`, follows the pan in `PdfInk.applyInput`). `BarPdfView` (`PdfPagesView.swift`) holds
  `paging` and `first` and takes the keys.
- In «По страницам» PDFKit shows one view (`.singlePage`, `.twoUp`), so a turn is `go(to:)` at once and nothing scrolls to
  another page, the sheet being seen on its way in pictures (`PdfPassing.swift`, [pdf](pdf.md)); «Лентой» is the continuous document of before.

## The page

- `ipad-page/page-turning.ts`: `pageView` (the row's layout, `data-turning`, `data-size` in `Web/score.css`), `turn`,
  `showView` (for `showPage` in `page-navigation.ts`), `showPlace` (a place gone to), `keepView` after a resize, scrolled so
  that the line worked on stays at its height, else the system at the top there (#1351; `page-top.ts`: the view's top noted in the room laid out, at once where the page scrolls itself, `scrollView`; `keepTop`; a place gone to as the room changes shown again in the new one, `goThere`, `forgetGone`; room held under
  a page too short for it by `page-foot.ts`, `holdView`; `tests/pages/panel-beside.mjs`); owns the
  view shown. No tap turns the page: the screen's edge is the paper's as anywhere (#1221). A finger moves the row (v1.7.1): `score.css` snaps a view into the room, a flick one view, up and down only
  on a view taller than it (`data-taller`, by `placeView`); the row at rest with no finger on it and no stroke written
  (`holdTurningWhileWriting`), it rests on the nearest view only when the player moved it (a finger, a wheel: a turn by
  hand), else on the view shown (`settle`, `restingView` of `page-turn.ts`): a scroll nobody made, as the browser
  snapping again when the iPad turns, never turns the pages. Commands `pageView` and `turn`. The half page ahead and following the music: [`workspace-paging-ahead.md`](workspace-paging-ahead.md).
  The row let go rests by a timer and the frame after it (`page-row-rest.ts` `settleSoon`, `settle`; `restNow` at once): `page-rest`.
- «Лентой» in `Web/score.css`: two pages to a row in landscape, the last alone in the middle; with `size` «width», which only the window
  «Падающие ноты» asks for with it, one page across the room.
- `page-layout.ts`: `inView` counts only the pages across the room while the pages turn; `roomInView` is the room above
  the roll's drawer, what a view taller than the room scrolls by. `page-ink.ts` sizes the ink layer to the row.

## Concert mode (v1.7 e-7)

ADR 0036 §4, spec §5. `PageViewModel.concert` (`choose(concert:)`), on and off by the piece screen's «Игра с листа»
(`PolkaPieceReading`, its cover `PolkaSightReading`, canvas B-27: only the pages turn, by a tap or a swipe; the exit
slider of 17.12, Esc or Cmd+. leave). Not remembered (brief 4.2.11, answer 3 of 7.22): the model's state for the piece open, never kept on the
device; `pieceClosed` (`LibraryModel`'s `pieceLeft`: the library or another piece) turns it off, but for the next piece of the stack (`nextAtSight`, set by
`PolkaSightInTurn`, [polka-shared](polka-shared.md)). A turn past the first or the last view is told: `TurningWebView.past` (`tellsPast`), a PDF's `PageTurnGestures.past`;
`showEnd` brings the first screen or the last, `atEnd` (`ScoreController.pages`, `PdfController`, by `Pdf/PdfEnd.swift`) says that a turn forward has nowhere to go. `ScoreConcert.swift`:
the page told (`showConcert`, `sendConcertNow`; `ipad-page/page-concert.ts`, `score.css` `data-concert`).

## Tests

`tests/ipad/MotiffLabTests/PageViewTests.swift` (settings, keys, swipes, the pinch's hold), `ConcertModeTests.swift`,
`PdfPagingTests.swift` (the PDF's rules, view, keys and strokes), `PdfPaperTests.swift` (its pages as paper); node tests `page-turn`, `page-concert`; page scenarios
`score-page-turn` and `score-page-drag`; the baseline's `tests/ipad/Baseline/PageViewBaselineTests.swift`;
`MotiffLabScreens/PolkaPieceUITests.swift` (sight-reading), `ScreensUITests.swift` (`turn`: the page kept through a
rotation; `half-page`), `SpeedUITests.swift` (`page-turn`).
