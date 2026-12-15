# Code map: iPad `Workspace/`, «Вид страницы» and paging

Part of [`workspace.md`](workspace.md). v1.7 e-3 (the notes), e-4 (the PDF), ADR 0036 section 3, spec score-reading §4:
«По страницам» (one view at a time, the default) or «Лентой» (the continuous document as before), and the size for each
screen shape, one choice for both views. «Ноты крупнее» (e-6), the notes laid out again for the screen:
[`workspace-larger-notes.md`](workspace-larger-notes.md); the half page ahead and following the music (e-5):
[`workspace-paging-ahead.md`](workspace-paging-ahead.md). The notes' rules are pure in `Scripts/score/page-turn.ts`
([`../score.md`](../score.md), «Turning the pages»); the PDF's, the same rules for PDFKit, in `Pdf/PdfPaging.swift`.

## Swift

- `Platform/PageViewSettings.swift` ([`platform.md`](platform.md)): what the player chose, kept on this iPad, its one
  owner `PageViewModel.shared`; `Shown` is the view for one screen shape (a window wider than tall is landscape).
- `Platform/PageTurnInput.swift`, what turns the pages on both views: `PageTurnKey` (arrows, Page Up / Down, pedals; one
  per view, `pageKeys`: whether they turn, `commands` first and ahead of the system's scrolling, the view's own by the
  same keys dropped, none while a field is typed in, and `press`) and `PageTurnGestures`:
  with `swipes` (the PDF; on the notes a finger moves the row itself, v1.7.1) the swipes, by the pointers and fingers of
  the scroll view's pan (`follow`), none where the view `refuses` the touch; two fingers tapped twice restore the size;
  with `edgeTaps` (the PDF) a tap within `--h-touch` of either edge (`edgeTurn`), not where one finger writes.
- `PageViewMenu.swift`: `ViewButton` («Вид», v1.11: the `eye` icon (words item; Navigate keeps `scroll`) and its word in `ScoreBar` and the PDF's bar,
  its menu «Вид страницы» and, on the notes, the layers ⓘ held) and
  `PageViewMenu` (`SegmentedChoice`s; the sizes only with «По страницам», dimmed above 100 %, E-score-19; «Вернуть
  размер» dimmed at the chosen size; the row «Ноты крупнее», `LargerNotesChoice` in a `PageStepper`, on the notes only).
- `ScorePaging.swift`, `ScoreController`'s part: `showPageView` (the page is told the view now and after every render,
  `sendPageViewNow`), `focusPage` (the web view takes the keys while nothing is typed in), `turn`, `restoreSize`,
  `holdPinchWhilePlaying`, `turnsNow` (no turn from Swift while a stroke is written, `InkInput.down`). `TurningWebView`,
  the controller's web view, which takes the page-turn keys. The controller's `pageTurns` only restore the size: a
  finger moves the notes' row of pages itself (the web view's scroll, its direction locked in «По страницам»).
- The pinch's one writer is `InkInput` (`pinchHeld` with a stroke's hold, [`ink.md`](ink.md)); held, each position the
  music reports holds it again, should WebKit have let it go.
- `ScoreScreen.swift`: tells the controller the view as the screen opens, turns or changes shape
  (`shown(landscape:)`), VoiceOver's next and previous page actions, and the page's focus back when a field lets go.
  `Strips.swift` hands the top strip the screen's shape too.

## The PDF (v1.7 e-4)

- `Pdf/PdfPaging.swift`: `PdfTurn`, the rules as numbers (PDFKit's layout for the view, `perView`, `viewStart`,
  `turnedTo`, `viewPages`, two side by side as PDFKit's pairs from page 1 or as a book from page 2, `within` for «По
  ширине», `widthFit` for «По ширине» read from PDFKit's own whole fit, a page `shown` as turned); the copies of page-turn.ts's rules are kept equal by one
  case table, `tests/contracts/page-turn.json` (node test `page-turn`, `PdfPagingTests`). `BarPdfView`'s part: `apply`
  (the view for the shape, the page in view kept), `showView`, `fit` (in `layoutSubviews`, once the view has its size),
  `fitted`, `turn` (measured from where the page rests, `restOffset`), `restoreSize`, `zoomed`, `pagesShown` (the bar's
  pages), `focusPages`; `PdfController`'s: `turn` (none while a stroke is written), `attachTurns`
  (its `pageTurns` with edge taps; follows the pan in `PdfInk.applyInput`). `BarPdfView` (`PdfPagesView.swift`) holds
  `paging` and `first` and takes the keys; `PdfScreen` hands `PdfPages` the view, VoiceOver's actions and the focus back.
- In «По страницам» PDFKit shows one view (`.singlePage`, `.twoUp`), so a turn is `go(to:)` at once and nothing scrolls to
  another page; «Лентой» is the continuous document of before.

## The page

- `ipad-page/page-turning.ts`: `pageView` (the row's layout, `data-turning`, `data-size` in `Web/score.css`), `turn`,
  `showView` (for `showPage` in `page-navigation.ts`), `showPlace` (a place gone to), `edgeTapped` (from
  `page-taps.ts`, after the marks, the handles and a pointer that writes), `keepView` after a resize; owns the view
  shown. A finger moves the row (v1.7.1): `score.css` snaps a view into the room, a flick one view, up and down only
  on a view taller than it (`data-taller`, by `placeView`); the row at rest with no finger on it and no stroke written
  (`holdTurningWhileWriting`), the nearest view is the one shown (`settle`), a turn by hand if a finger took it there. Commands `pageView`
  and `turn`. The half page ahead and following the music: [`workspace-paging-ahead.md`](workspace-paging-ahead.md).
- `page-layout.ts`: `inView` counts only the pages across the room while the pages turn; `roomInView` is the room above
  the roll's drawer, what a view taller than the room scrolls by. `page-ink.ts` sizes the ink layer to the row.

## Concert mode (v1.7 e-7)

ADR 0036 §4, spec §5, E-concert-1 to 8. `PageViewSettings.concert` (`choose(concert:)`; off only by the library's
label); left on the piece open by the corner (`PageViewModel.leaveConcert`, `concertShown`; `pieceClosed`, decision 36,
called by `LibraryModel.piece`'s `pieceLeft` as Back or another piece replaces it).
In from `PageViewMenu`; `Strips(bare:)`; `Platform/ConcertCover.swift` over the pages takes every touch (halves and
swipes through the view's `turn`, «Лентой» a proxy scroll view, the corner held, no swipe back, one VoiceOver element).
`ScoreConcert.swift`: the page told (`ipad-page/page-concert.ts`, `score.css` `data-concert`); what goes as it comes on
is `ScoreWorkspace.concertChanged` (`ScoreWorkspaceReactions.swift` since v2.0 stage 0; the PDF's `concertCame`). The label: `LibraryView`.

## Tests

`tests/ipad/MotiffLabTests/PageViewTests.swift` (settings, menu, keys, swipes, the pinch's hold), `ConcertModeTests.swift`, `PdfPagingTests.swift`
(the PDF's rules, view, keys and strokes); node tests `page-turn`, `page-concert`;
page scenarios `score-page-turn` (VIEW-12, VIEW-14, VIEW-15, VIEW-17) and `score-page-drag` (VIEW-12, VIEW-15); the baseline's `tests/ipad/Baseline/PageViewBaselineTests.swift`
(VIEW-12 to VIEW-14, VIEW-16) and `ConcertBaselineTests.swift` (VIEW-17); `MotiffLabScreens/ScoreJourneys.swift` presses «Вид страницы»; `PictureJourneys.swift` photographs its menu, «Лентой» and concert mode (left by the corner, turned off by the library's label).
