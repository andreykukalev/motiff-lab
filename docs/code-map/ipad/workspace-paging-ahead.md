# Code map: iPad `Workspace/`, the half page ahead and following the music

Part of [`workspace.md`](workspace.md), beside [`workspace-paging.md`](workspace-paging.md) (the views and the turns).
v1.7 e-5, spec score-reading §4.1: «Половина страницы заранее» on the notes and the PDF, the pages turning by themselves
while the music plays, a place gone to opening its page. The rules are pure in `Scripts/score/page-turn.ts`
(`halfLine`, `aheadCut`, `aheadHalves`, `aheadStep`, `followed`; [`../score.md`](../score.md)); `halfLine`, `aheadCut`
and `aheadStep` also in `PdfTurn` (`Pdf/PdfPaging.swift`), kept equal by `tests/contracts/page-turn.json`
(`aheadHalves`, the half over the room of a page across the width, is the notes' alone: the PDF's view is kept code
no screen of 2.0 shows, and its half stays with a page whole).
Edge cases E-score-20 to 25.

## The page

- `ipad-page/page-ahead.ts`: the next page's top half over the page (`partOn` from the geometry's systems by
  `aheadHalves`: over the page whole in the room, or over the room at the last screen of a page across the width, the
  next page's top `shift` lower; `showAhead`, `hideAhead`, `hideAheadScrolledAway` when a finger scrolls the page under
  it, `aheadShown`, `aheadCovers`): a copy of the next page and the pencil's marks in `#ahead`
  (`Web/score.css`), its picture under the page's own id and with no style of its own (`pageCopy`: Verovio scopes its style by
  the picture's id, and a style put in the document restyles every page, r-1), made
  again when the next page or the marks change; it takes its own presses, a tap shows the next page whole; event `ahead`
  (where it is, for Swift's `refusesInk`), and `onAheadChanged` (its one listener, the selection's menu, told as it
  comes or goes, E-score-26).
- `ipad-page/page-turning.ts`: `turn` steps by `aheadStep`; `aheadPart` (where the half may show: «Целиком», whole in
  the room, or «По ширине» at the page's last screen, Andrei, 2026-12-17; never two side by side, not zoomed in), `showNextAhead`, `viewAtSize`; `showPlace` (a place gone to opens the view that holds it,
  whole if it lies under the half; only a view taller than the room scrolls within itself, `viewTaller`: `reveal` in
  `page-navigation.ts`, the rings in `page-rings.ts`, «к игре» in `page-playheads.ts`); `besideView` (places out of sight
  across the row or under the half by `outOfSight`: the playhead, for the chip back, and the selection's runs, for its
  menu).
- `ipad-page/page-following.ts`: `followPlaying` (the view follows the music, from `page-sounding.ts`, by `followed`; no
  half on a loop that comes back above the line, `loopReturns`); the hand's hold (`turnedByHand`, from `turn` and a tap
  on the half) until `followTurnsAgain` (a new Play and «к игре» through `page-sounding.ts` `followAgain`, a touch on the
  playhead in `page-playheads.ts`).

## Swift

- `PageViewSettings.ahead` (off by default since 1.7.1, one choice for both shapes; kept over pages laid out for the
  screen, `onScreenPages`; kept as `motiff.pageView.halfAhead`), turned on and off by the switch «Полстраницы вперёд»
  in the piece screen's «Ещё», under «Страницами / Лентой» (`PolkaPieceMore`; brief 4.2.4, the owner's answer 1 of 7.22).
- `ScoreController.aheadArea` (published) from the page's `ahead` event; the piece screen of «Полка» names its halves; `ScorePaging.refusesInk` hands it to `InkInput.refuses`, so no
  stroke begins on the half. `ScorePlayheads.playhead` sends no follow while a stroke is written (`ink.down`).
- The PDF, on `BarPdfView` (`PdfPaging.swift`): `aheadPart` (the line between the page's bands of ink nearest its middle,
  `PdfTurn.inkRows` and `inkSpans` from a small picture of the page, kept per page in `inkBands`, `bands(ofPage:)`),
  `showAhead` (`PdfAheadView` in PDFKit's document view; turned on in the PDF's own «Ещё», `PdfViewSettings.ahead`),
  `hideAhead`, `aheadCovers` (no stroke begins on it, `PdfController.attachTurns`). The PDF does not play.

## Tests

Node test `page-turn` (the table, `aheadHalves`, `followed`); page scenario `score-page-turn` (the half, its presses, the drawer, the
following, the hand's hold, «к игре», a loop, a place gone to, the copy's staff lines), `score-page-turn-width` (the
half at «По ширине»: at the last screen, back, the next page, playing; none with two side by side) and
`score-page-drag-width` (Chromium: gone when a finger scrolls the page under it); `PageViewTests` (the setting, no
stroke on the half, the pinch held again); `PdfPagingTests` (the table, bands of ink, a printed page's line, the half,
zoomed in, a new size); `ScorePageContractTests` (the `ahead` event); `MotiffLabScreens/ScreensUITests.swift`
(`half-page`: «Целиком» chosen in «Ещё», «Половина перелистнута» and the next page whole).
