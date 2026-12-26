# Code map: the score's layers (`src/shared/Scripts/score`)

**Status (2026-11-27):** the web app is archived (ADR 0032); these modules live in `src/shared` because the iPad bundles
them ([0033](../architecture/adr/0033-repository-layout.md)). The pure selection rules and the hold timing are in
`Scripts/selection` ([`selection.md`](selection.md), v1.6 i-15).

The iPad's page (`score/ipad-page`, [`score-page.md`](score-page.md)) builds the layers with its host options and posts
what the player did to Swift. Node tests: `tests/shared/*.test.mjs` (after `tsc`). What protects the page as a whole:
the page scenarios `tests/contracts/page-scenarios/score-*.json` (SEL-01..04, PLAY-05, VIEW-03, …), replayed on
`score.html` in Chromium by CI (`node tests/pages/run.mjs`) and in the app's WKWebView (`PageScenarioTests.swift`); a
change to the engraving options (`score-page.ts`) fails the run's fixture check until the fixtures are remade.

## Geometry

- `excerpt.ts` (2.0, «Фразы»): bars engraved on their own in a small view of the iPad (`Web/excerpt.css`, `excerpt.js`;
  `PolkaNotesExcerptView`): `framedBars` (the bars the page names, `data-framed`), `frames` (one frame per run of
  neighbouring bars on a system, as high as the system), `frameBars` (draws them into the SVG). A row's start as a picture is the score page's
  (`ipad-page/page-pictures.ts`).
  Tests: `excerpt.test.mjs`.
- `page-reader.ts` (W3.13): one engraved page read from Verovio's SVG text in page units (`readPage`: a `PageReader`
  walk, a reader per `g.system`, `g.measure`, `g.staff`, `g.note`; `placedMatrix`), `staffFrames`, the page types and
  `Rect`, `FING` (a fingering digit's id, `page-fingering.ts`). Parser:
  `svg-parse.ts`. `page-shape.ts` (v1.7 e-6, DOM-free): the pages' shape (`pageShape`), the Contents' pictures' height, `markPageShape` (`--page-ratio` for `Web/score.css`).
- `closed-notes.ts` (v1.18 «Сначала сам»): `closeNotes`, which parts of Verovio's SVG hide in a closed stretch (heads,
  accidentals, stems, beams, rests, ledger dashes by the heads over them, slurs and ties by the note nearest their start,
  dynamics and pedal by their staff, E-closed-2 to 7), the heads and staves from the page's `PageGeometry`; drawn by
  `ipad-page/page-closed.ts`. `closed-beams.ts`: a beam's bar cut to its open notes (`cutBar`, `openSpans`), whole again
  from the points it keeps. Test: `closed-notes` (its page: `closed-page.mjs`).
- `lead-label.ts` (DOM-free): `placeLeadLabel`, the clear spot for the words of the bar before the place, or none
  (E-leadbar-5), and `clearSpot`, the first clear spot up or down; `ipad-page/page-lead-bar.ts` tells it what is printed there. Test: `lead-label`.
- `chord-legend.ts` (v1.9 и-1, ADR 0038, DOM-free): a guitar version's chord legend, each shape once as a small diagram
  (× and ○, four frets, the fret it starts from, under a capo the chord it sounds) under a caption; `legendLayout` fits
  it to its box in rows, never larger than a staff space; `legendSvg` writes it. Test: `chord-legend`.
- `score-geometry.ts`: `ScoreGeometry` places the pages read on screen and puts their bars in time (bars, systems,
  notes, `runs`, `band`, `bracket`, `barNear`, `edgeNear`, `playhead`, `tickAt`, `ring`, `barFrames`), `placeInBar`,
  `tickInBar`, `BRACKET_LIFT`, `BAND_PADDING`; a note has its notehead's box, the room right of it and its stem's end.
  Tests: `score-geometry`, `playhead-*`, `scrub-notes`.
- `whole-piece.ts`: `wholePiece`, the lines of the engraved pages small in columns (`WholeSheet`), as `ScoreGeometry` reads
  them: what each takes of its page and where it goes, each bar's box, time and the line its time takes across it
  (`ScoreGeometry.timeLine`), for «Вся пьеса» (`ipad-page/page-whole-piece.ts` draws its picture). Tests: `whole-piece`.
- `bookmark-levels.ts`: `bookmarkLevels`, the levels overlapping bookmarks stack on. Test: `score-bookmarks`.
- `head-marks.ts`: `placeHeadMarks` (where the marks at noteheads stand, pure, from the geometry: the musician's own
  digit beside its notehead or beyond the note by `OwnDigitRule`, a chord's digits a column; the app's digits and
  names clear of the staff and the bar's notes, a row beyond an own digit there), `nearestHead`. Test: `head-marks`.
- `head-mark-room.ts` (DOM-free, issue #1256): `homeBox`, a mark's box at that place by its size; `settleHeadMarks`, the
  app's marks clear of each other and of all round them, none for one with no room by its note (E-fingers-23, 24); looks
  by `lead-label.ts` `clearSpot`. Test: `head-mark-room`.

## Turning the pages

- `page-turn.ts` (v1.7 e-3, ADR 0036 section 3): «Вид страницы»'s rules, pure: `pageViewOf`, the views and the turns
  (`viewStart`, `turnedTo` one page at a time also for two side by side, `viewPages`), a view
  taller than the room (`withinView`), the view nearest after a pinch (`nearestView`); the half page ahead (v1.7 e-5:
  `halfLine`, `aheadCut`, `aheadStep`; `aheadHalves`, the two over what shows, the page or the room of a page across
  the width), the view following the music (`followed`), where the view rests for a place gone to or played
  (`restingTop`, `placeSeen`: under the reading line, in a low room its whole system) and a selection out of sight
  (`outOfSight`, r-1: the one rule of a place out of sight across the row, through `ipad-page/page-turning.ts`
  `besideView`, for the playhead's chip and the selection's menu). Applied by `ipad-page/page-turning.ts` ([`ipad/workspace-paging.md`](ipad/workspace-paging.md)). Tests: `page-turn`, `page-resting`.

## Selection

- `selection-layer.ts`: `SelectionLayer` draws the band (`geometry.band`), the dot handles and places the menu (`menuPlace`,
  `MenuDragger`; no menu while the host says the selection is `away`, E-score-26); `showPlaced` shows the place rule's gesture. Builds `SelectionHandles` (`selection-handles.ts`, a
  handle's drag and arrow keys). The press of v0.6.1 (`selection-press.ts`), which acted only before Swift's first
  `input`, went in v1.6 r-3 (the lead's decision 33): every press on the notes is the place layer's.
- `selection-place-layer.ts` (v0.6.2 S2): `PlaceLayer` takes the presses while `placesOn()` (`page-selection.ts`:
  `input.places` and Select), shows the gesture through `SelectionLayer.showPlaced`, posts `chosen`, `picked`,
  `cleared`, `zoomSelection`; autoscroll in `view()`; `selection-place-touches.ts` (`PlaceTouches`) keeps from
  WebKit the stylus' touches while on, never where it writes (`takesStylus`: a touch kept from its start reaches no gesture over the
  web view, the pen's `InkGesture` neither, #1381) (on a sign too, `OWN_TARGETS`, whose click is then the layer's) and a finger's on an edge, and the layer hands a tap of such a touch, which brings no
  click, to the page (`PlaceHost.tapped`: a click at its point); where a press landed is `selection-place-press.ts`
  (`pressedPlace`, `ringAt`, their `PressHost`; by the kit's gestures, `onNotes`, a tap off the notes is the page's by any pointer, and
  never takes the place away); `handleAt` (only an edge's
  ring, the kit's `hit-place-edge` round its centre under the foot, `edgeRings` of the draw file, beats a playhead's, 0.9: `onEdgeHandle`); a span let
  go is read as the selection until `settle()`. Its edges and
  overlays (`.sel-edge`, ghost, addition, targets, `.sel-trace`) are drawn by `selection-place-draw.ts` (W3.14).
- `sheet-taps.ts` (kit rules, «Скрыть панели»; 2.0): `tapOwner`, pure: whose a point of the sheet is, `notes` (the place
  whole, its edges, the cursor's strip, a system with its slack, a notehead with its own), `paper` (a margin or a gap of at
  least `polka-size-paper-margin`; the slack gives way to it along the view's sides) or `neither` (a narrower gap). The one
  owner of the zones: the page's taps, «Ноты крупно»'s card (`cardOwner`) and the place layer (`PressHost.onNotes`) ask it through
  `ipad-page/page-sheet.ts`, and nobody measures a zone beside it. `short-press.ts`: `ShortPress`, whether the last press
  was a short tap of one finger, never the stylus's (`follow` listens; the lanes' page has its own), and `tapSlop`, how far a tap may move (`drag-start`, 10), which the place layer goes by too; a press the app takes for a tap all the same is `forgive`n (`ipad-page/page-touch.ts`). Tests:
  `sheet-taps` (a sweep over the whole view of both appearances of the page), `page-paper-tap` (what the page tells the app, over
  the shared stand-in `tests/shared/page-stand-in.mjs`).
- `selection-boxes.ts` (`bandBoxes`, `setBox`, `ordered`, `onMusic`), `selection-beats.ts`
  (`ScoreBeats`), `selection-menu.ts`, `menu-drag.ts` (the menu keeps below the top the page gives, `--menu-top`: on the
  iPad its strips, v1.7 e-1; else the web's bar, `MENU_TOP`).
- `colour-bars.ts` (v0.10 d-5): the pen's colour bars. `page-colouring.ts` builds a second `PlaceLayer` for them (no
  selection, `edges: false`), so they colour exactly as Select selects; it posts `coloured` {start, end} and never
  changes the selection.
  Highlights draw cut where they start and end inside a bar (`highlightRuns`, `ScoreBeats.cutEdges`).

## Phrases

- `bar-numerals.ts`: how the page writes bars («8.», «5–8», from the pickup «0.3–4»; kit «Такты числами») and the
  address of a stretch of time in the `NumberedBar`s the app sends («0.3–4.2», «4.3–8»), the copy of Swift's `BarSpan`
  (`Platform/BarSpan.swift`) and `BarBeats.address(of:)`.
- `phrase-signs.ts` (2.0, the phrases on the sheet): where a sign by hand stands and what the boundary tool does, with no
  DOM: `placeSign` and `clearOf` (right of a printed mark, never over it; a name cut before a printed mark and at the sign's end; between
  `CloseSystems` it comes down from the kit's height until its ink is clear of the system above), `targetOver` and `splitTargets` (the 44 pt
  targets, two that meet share the gap), `boundaryStops`, `nearestStop`, `stopIn` (the stop nearest an x across a bar; in the piece's last bar past the last
  note, the piece's end, where a boundary closes the last phrase), `boundaryTap` (set, or remove on a boundary),
  `boundaryDrop` (a boundary dragged, kept between its neighbours), `boundaryCaption` («1–4 · 5–8»). Drawn by
  `ipad-page/page-phrases.ts` (the signs) and `ipad-page/page-phrase-tool.ts` (the boundaries).
- `label-signs.ts` (2.0 PR 8, the labels of приёмы on the sheet): `placeLabel`, where a place's sign stands, with no
  DOM: right of the place's start above the staff, moved right past whatever is printed or written by hand there
  (`clearOf`) and until its target covers no other target (`targets`: the phrases' numbers and letters, the signs
  placed before it) while it starts in the place's first bar, else a row or more higher, never into the system above
  (`LabelAnchor.ceiling`), else its icon alone (`placeIcon`): over the numbers, in their row after the name or at the
  place's end, or under the number; its target a touch target high (`targetOver`). A name in the icon's way
  (`movesNames`) is cut before it or moved after it (`nameBeside`, drawn by page-phrases.ts `moveName`).
  Drawn by `ipad-page/page-labels.ts`. Tests: `tests/shared/label-signs.test.mjs`.

## Not reached by the iPad's pages (W0.6, measured 2026-11-16; written down, not cut)

`score-page.ts` is loaded by no page (the A4 layout the node tests and `Engraver.swift` share).

- Members: `PhraseCard`, `createPhraseCard` (the page uses `cardLayout`); `ScoreRules`, `ScorePan` (it uses `modeOf`,
  `beatUnder`); `readMarks`, `writeMarks`, `anchorBar`, `MIN_POINT_DISTANCE`, `TAP_DISTANCE`; `ScoreGeometry.barToPage`,
  `pageOf`; `MenuPin.moving`; `dispose` of `SelectionLayer`, `PlaceLayer`, `ScorePress`, `ScorePlayheadMarks`; `num`;
  `PlayheadPress.owns`; `next` and its steps in `playback-model.ts`; `applyTheme`,
  `applyStoredTheme`, `themeChoice`; `applyLanguage`, `clampSplit`.
- Branches: the dot handles draw in Select with `places()` false, which is in focus: confirm on the device before
  cutting.

The Swift side of the selection: [`ipad/selection.md`](ipad/selection.md).
