# Code map: iPad `Workspace/`, «Вид страницы», «Ноты крупнее» and paging

Part of [`workspace.md`](workspace.md). v1.7 e-3, ADR 0036 section 3, spec score-reading §4: «По страницам» (one view at a
time, the default) or «Лентой» (the continuous document as before), and the size for each screen shape. The rules are
pure in `Scripts/score/page-turn.ts` ([`../score.md`](../score.md), «Turning the pages»).

## Swift

- `Platform/PageViewSettings.swift` ([`platform.md`](platform.md)): what the player chose, kept on this iPad, its one
  owner `PageViewModel.shared`; `Shown` is the view for one screen shape (a window wider than tall is landscape).
- `PageViewMenu.swift`: `PageViewButton` (the bar's `scroll` icon in `ScoreBar`, before More) and `PageViewMenu`
  (`SegmentedChoice`s; the sizes only with «По страницам», dimmed above 100 %, E-score-19; «Вернуть размер» dimmed at the
  chosen size; the row «Ноты крупнее», `LargerNotesChoice`, on the notes only).
- `ScorePaging.swift`, `ScoreController`'s part: `showPageView` (the page is told the view now and after every render,
  `sendPageViewNow`), `focusPage` (the web view takes the keys while nothing is typed in), `turn`, `restoreSize`,
  `holdPinchWhilePlaying`. `PageTurnKey` (arrows, Page Up / Down, pedals) and `TurningWebView`, the controller's web
  view, whose `UIKeyCommand`s go ahead of WebKit's scrolling. `PageTurnGestures`: the swipes, by the pointers and fingers
  of the scroll view's pan (`follow`, from `ScoreInput.applyInput`), none on a handle (`InputRules.reaches`) and none
  while a stroke is written (`InkInput.down`); two fingers tapped twice restore the size.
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

## The page

- `ipad-page/page-turning.ts`: `pageView` (the row's layout, `data-turning`, `data-size` in `Web/score.css`), `turn`,
  `showView` (for `showPage` and `reveal` in `page-navigation.ts`), `edgeTapped` (from `page-taps.ts`, after the marks,
  the handles and a pointer that writes), `keepView` after a resize; owns the view shown; at the chosen size after a
  pinch or a stray scroll, the nearest view (`listenTurning`). Commands `pageView` and `turn`.
- `page-layout.ts`: `show` takes `screen` (pages of the room's shape: `data-screen`, one column in «Лентой») and sets
  `--page-ratio` from the engraved page (`pageShape`), which every page size in `Web/score.css` uses. `inView` counts only the pages across the room while the pages turn; `roomInView` is the room above
  the roll's drawer, what a view taller than the room scrolls by. `page-ink.ts` sizes the ink layer to the row.

## Tests

`tests/ipad/MotiffLabTests/PageViewTests.swift` (settings, menu, keys, swipes, the pinch's hold); `LargerNotesTests.swift`
(the options, the room, the step, the layout made once); node tests `page-turn` and `score-geometry` (a pencil mark on its
bar in the layout for the screen);
page scenario `score-page-turn` (VIEW-12); `MotiffLabScreens/ScoreJourneys.swift` presses «Вид страницы».
