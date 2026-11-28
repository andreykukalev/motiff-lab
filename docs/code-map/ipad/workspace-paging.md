# Code map: iPad `Workspace/`, «Вид страницы» and paging

Part of [`workspace.md`](workspace.md). v1.7 e-3 (the notes), e-4 (the PDF), e-5 (the half page ahead, the pages following
the music, a place gone to), ADR 0036 section 3, spec score-reading §4:
«По страницам» (one view at a time, the default) or «Лентой» (the continuous document as before), and the size for each
screen shape, one choice for both views. «Ноты крупнее» (e-6), the notes laid out again for the screen:
[`workspace-larger-notes.md`](workspace-larger-notes.md). The notes' rules are pure in `Scripts/score/page-turn.ts`
([`../score.md`](../score.md), «Turning the pages»); the PDF's, the same rules for PDFKit, in `Pdf/PdfPaging.swift`.

## Swift

- `Platform/PageViewSettings.swift` ([`platform.md`](platform.md)): what the player chose, kept on this iPad, its one
  owner `PageViewModel.shared`; `Shown` is the view for one screen shape (a window wider than tall is landscape), with
  «Половина страницы заранее» (`ahead`, one choice for both shapes, its switch in `PageViewMenu` at «Страница»).
- `Platform/PageTurnInput.swift`, what turns the pages on both views: `PageTurnKey` (arrows, Page Up / Down, pedals; one
  per view, `pageKeys`: whether they turn, `commands` first and ahead of the system's scrolling, the view's own by the
  same keys dropped, none while a field is typed in, and `press`) and `PageTurnGestures`:
  the swipes, by the pointers and fingers of the scroll view's pan (`follow`), none where the view `refuses` the touch
  (the notes' handles, `InputRules.reaches`); two fingers tapped twice restore the size; with `edgeTaps` (the PDF) a tap
  within `--h-touch` of either edge (`edgeTurn`), not where one finger writes.
- `PageViewMenu.swift`: `PageViewButton` (the bar's `scroll` icon in `ScoreBar` and the PDF's bar, before More) and
  `PageViewMenu` (`SegmentedChoice`s; the sizes only with «По страницам», dimmed above 100 %, E-score-19; «Вернуть
  размер» dimmed at the chosen size; the row «Ноты крупнее», `LargerNotesChoice` in a `PageStepper`, on the notes only).
- `ScorePaging.swift`, `ScoreController`'s part: `showPageView` (the page is told the view now and after every render,
  `sendPageViewNow`), `focusPage` (the web view takes the keys while nothing is typed in), `turn`, `restoreSize`,
  `holdPinchWhilePlaying`, `turnsNow` (no turn from Swift while a stroke is written, `InkInput.down`), `refusesInk` (no
  stroke begins on the next page's top half, where the page's `ahead` event says it is, `aheadArea`). `TurningWebView`,
  the controller's web view, which takes the page-turn keys. The controller's `pageTurns` follow its pan
  (`ScoreInput.applyInput`) and refuse the handles.
- The pinch's one writer is `InkInput` (`pinchHeld` with a stroke's hold, [`ink.md`](ink.md)); held, each position the
  music reports holds it again, should WebKit have let it go. `InkInput.refuses` is where no stroke begins.
- `ScoreScreenReactions.swift`: ДНК's «show in score» opens the passage's page while the pages turn (`reveal`).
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
- The half page ahead (v1.7 e-5) on `BarPdfView`: `aheadLine` (where the page's halves part: `PdfTurn.inkRows` reads
  the page's rows of ink from a small picture of it, `inkSpans` its bands, `halfLine` the line, as the notes'),
  `showAhead` (a picture of the next page's top down to `aheadCut`, over the page, with the hairline and a tap that shows
  it whole), `hideAhead`, `aheadCovers` (no stroke begins on it, `attachTurns`); `turn` steps by `aheadStep`. The PDF
  does not play, so it has no following.
- In «По страницам» PDFKit shows one view (`.singlePage`, `.twoUp`), so a turn is `go(to:)` at once and nothing scrolls to
  another page; «Лентой» is the continuous document of before.

## The page

- `ipad-page/page-turning.ts`: `pageView` (the row's layout, `data-turning`, `data-size` in `Web/score.css`), `turn`
  (the half page ahead first, `aheadStep`), `showView` (for `showPage` in `page-navigation.ts`), `showPlace` (a place
  gone to opens the view that holds it, whole if it lies under the half: `reveal`, the rings in `page-rings.ts`, «к
  игре» in `page-playheads.ts`), `followPlaying` (the view follows the music, from `page-sounding.ts`, by `followed`;
  a turn by hand while it plays holds it, `heldOn`, until `followTurnsAgain`), `besideView` (the playhead out of sight
  across the row, for the chip back to it), `edgeTapped` (from `page-taps.ts`, after the marks, the handles and a
  pointer that writes), `keepView` after a resize; owns the view shown; at the chosen size after a pinch or a stray
  scroll, the nearest view (`listenTurning`). Commands `pageView` and `turn`.
- `ipad-page/page-ahead.ts`: the next page's top half over the page (`showAhead`, `hideAhead`, `aheadShown`,
  `aheadCovers`, `lineOn` from the geometry's systems): a copy of the next page and the pencil's marks in `#ahead`
  (`Web/score.css`), which takes its own presses; event `ahead` (where it is, for Swift's `refusesInk`).
- `page-layout.ts`: `inView` counts only the pages across the room while the pages turn; `roomInView` is the room above
  the roll's drawer, what a view taller than the room scrolls by. `page-ink.ts` sizes the ink layer to the row.

## Tests

`tests/ipad/MotiffLabTests/PageViewTests.swift` (settings, menu, keys, swipes, the pinch's hold, no stroke on the half),
`PdfPagingTests.swift` (the PDF's rules, view, keys, strokes and half page ahead); node test `page-turn` (with
`followed`);
page scenario `score-page-turn` (VIEW-12); `MotiffLabScreens/ScoreJourneys.swift` presses «Вид страницы».
