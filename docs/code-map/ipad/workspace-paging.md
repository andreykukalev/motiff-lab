# Code map: iPad `Workspace/`, «Вид страницы», «Ноты крупнее» and paging

Part of [`workspace.md`](workspace.md). v1.7 e-3 (the notes), e-4 (the PDF), ADR 0036 section 3, spec score-reading §4:
«По страницам» (one view at a time, the default) or «Лентой» (the continuous document as before), and the size for each
screen shape, one choice for both views. The notes' rules are pure in `Scripts/score/page-turn.ts`
([`../score.md`](../score.md), «Turning the pages»); the PDF's, the same rules for PDFKit, in `Pdf/PdfPaging.swift`.

## Swift

- `Platform/PageViewSettings.swift` ([`platform.md`](platform.md)): what the player chose, kept on this iPad, its one
  owner `PageViewModel.shared`; `Shown` is the view for one screen shape (a window wider than tall is landscape).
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
  `holdPinchWhilePlaying`, `turnsNow` (no turn from Swift while a stroke is written, `InkInput.down`). `TurningWebView`,
  the controller's web view, which takes the page-turn keys. The controller's `pageTurns` follow its pan
  (`ScoreInput.applyInput`) and refuse the handles.
- `ScoreLargerNotes.swift` (v1.7 e-6, spec §4.3): «Ноты крупнее». `LargerNotesModel` (the controller's `largerNotes`):
  the piece's step as music-core answers it (`largerNotes`, `largerNotes.set`; the project file is its one owner, written
  with the piece by `ScoreWorkspaceLife.save`), the layouts made for the screen, kept by their options
  (`Engraver.larger`), and which one is shown (`PagesInView.layout`: the strip's «крупно», the Contents' pages).
  `ScreenPage.size`: the room the screen has for its orientation, never the window's (E-score-15). The controller's part:
  `chooseLargerNotes` (from the menu's row), `screenShaped` (from `ScoreScreen`), `pagesToShow` (what `render` shows: the
  newest layout wanted, else the A4 pages). Notes shown over the piece have no step and keep the A4 pages.
- The pinch's one writer is `InkInput` (`pinchHeld` with a stroke's hold, [`ink.md`](ink.md)).
- `ScoreScreen.swift`: tells the controller the view as the screen opens, turns or changes shape
  (`shown(landscape:)`, and `screenShaped` for «Ноты крупнее»), VoiceOver's next and previous page actions, and the
  page's focus back when a field lets go.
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
  `showView` (for `showPage` and `reveal` in `page-navigation.ts`), `edgeTapped` (from `page-taps.ts`, after the marks,
  the handles and a pointer that writes), `keepView` after a resize; owns the view shown; at the chosen size after a
  pinch or a stray scroll, the nearest view (`listenTurning`). Commands `pageView` and `turn`.
- `page-layout.ts`: `show` takes `screen` (pages of the room's shape: `data-screen`, one column in «Лентой») and sets
  `--page-ratio` from the engraved page (`pageShape`), which every page size in `Web/score.css` uses. `inView` counts only the pages across the room while the pages turn; `roomInView` is the room above
  the roll's drawer, what a view taller than the room scrolls by. `page-ink.ts` sizes the ink layer to the row.

## Tests

`tests/ipad/MotiffLabTests/PageViewTests.swift` (settings, menu, keys, swipes, the pinch's hold), `PdfPagingTests.swift`
(the PDF's rules, view, keys and strokes), `LargerNotesTests.swift` (the options, the room, the step, the layout made
once); node tests `page-turn` and `score-geometry` (a pencil mark on its bar in the layout for the screen);
page scenario `score-page-turn` (VIEW-12); `MotiffLabScreens/ScoreJourneys.swift` presses «Вид страницы».
