# Code map: the iPad's score page (`src/shared/Scripts/score/ipad-page`)

**Status (2026-11-20, v1.2 i-1):** the page that was `src/ipad/App/Web/score.js` (1,808 lines of plain JavaScript) is
TypeScript modules here, typed by `Scripts/score/page-contract.ts` (decision record 0031, step 11; audit W2.13), in the
type, lint, duplicate and size checks like the rest of `src/shared/Scripts`. Behaviour as before. The shared layers it
builds: [`score.md`](score.md).

## How the app loads it

`ScoreController` loads `Web/score.html` (`BundleSchemeHandler`; the kit «Полка»'s page since the 2.0 cutover, its CSS `polka-tokens.css` and `score.css`), which loads `Web/score.js`, now only the entry: one
`import "../score/ipad-page/page.js"`. `dotnet build src/shared` compiles the modules to `wwwroot/js/score/ipad-page/`,
which `project.yml` bundles with the rest of `wwwroot/js/score` as `score/`. The `dependencies` check follows the imports
from `Web/*.js` through these modules into the bundled folders.

The page is loaded before a piece opens: `ScorePageSpare` (Workspace) keeps one web view with `score.html` loading or ready,
made as the library shows and a second after a piece lands; `ScoreController` takes it and only draws, else makes one
(a new web view took about 2.3 s on the simulator before WebKit started its page). A page with nothing on it is told
`pageView` before `show` (`ScoreController.render`), so its first pages are laid out once. `#pages` is `aria-hidden`:
VoiceOver reads the app's elements over the notes (`PolkaPieceNotes`), and any client of the accessibility tree
(VoiceOver, the UI tests' queries) made WebKit describe every sign of Verovio's, half a second of the page's one
thread (#1229). What a UI test looks for in the page (`webViews.buttons`) lies in `body`, beside `#pages`.

## The contract

`page-contract.ts`: `PageCommands` (the functions of `window.motiff`, Swift's `PageCommand`, with what each takes and
answers), `PageEvents` (the 25 message kinds, Swift's `PageEvent.Kind`, with what each carries; `performanceBar` with
`MarkerTap`), `PageMessage`, and the `Window` globals. `page-sign-marks.ts`: the musician's phrases and labels as they are sent to it. `page-tool-marks.ts`: what the tools of 2.0 stage 3 lay over
the notes, as the commands take them (`PageCountMark`, `PageDifferBar`, `PageRoundChord`). The names are `tests/contracts/score-page.json`:
`tests/shared/score-page-contract.test.mjs` checks the interfaces, `page.ts`'s `window.motiff` and every `post(…)` of
the modules against it, and that `Web/score.js` holds no page code; `ScorePageContractTests` checks Swift.

## Modules (one part of the page each)

- `page.ts`: the entry. Calls each module's `install…`/`listen…` in the order the old page made its listeners and
  elements (the order a press reaches the layers), sets `window.motiff` (`satisfies PageCommands`), posts `"ready"`.
- `page-state.ts`: what several modules read (`state`: the pages' SVG, timeline, geometry and frames, pen, mode, input
  rules, focus, the playback model, beats, highlights' bands), each field written by one module; `post` (the only way to
  Swift), `pointerRules`, `tapRules` (a mouse taps by the finger's rules), `documentPoint`, `READING_LINE_PX`. DOM-free at load (node test `score-page-state.test.mjs`).
- `page-layout.ts`: `show` (with `screen`, pages laid out for the screen: `markPageShape` of `../page-shape.ts`, v1.7
  e-6), `engravedPages`, `layout` (places every mark again and posts `laid`, the same
  pages in view or not: what Swift read from `frames` is old), `inView`, `inset`, `frames`; the scroll and resize listeners.
- `page-mark-place.ts` (r-1): the mark a card shows at, followed (`markMoved` on a scroll or layout, in points with its
  top: `windowPoint`; taken out of sight by a scroll, not a new layout, `markAway` and forgotten, v1.4 a-1); forgotten by `markForgotten`, a press, `show`.
- `page-ink.ts`: the pencil (`anchor`, `rub`, `rubEnd`, `draw`, `strokeShown`), owns the marks and the rubbing: a mark met is cut
  under the eraser as it moves (`../eraser.ts`, pure), and only the paths that changed are drawn (`pathsOf`). `placed` says where a mark is shown, for
  the drawing and the eraser alike: at its bar, moved into its page's room (`../mark-room.ts`, pure; #1354) where its shape
  reaches past it, except a mark made since the last layout; `framesAt`
  gives a new stroke the bars of its own page. `strokeShown`: whether a kept mark is to be seen. The look is `score.css`'s and the grain `score.html`'s
  (`#grain`), the same as the live line's (`Ink/LiveInkView`, `InkPaint`). Tests: `page-ink`, `mark-room`.
- `page-flags.ts` (NT-02, #1440): the flags where the places in the bookmarks start, signs that take no tap: `flagOf` and `putFlag` beside a
  phrase's number or a part's letter (`page-phrases.ts`), `makeFlags` alone. Which ticks: the command `bookmarks`. Tests: `tests/pages/flags.mjs`.
- `page-label-carry.ts` (#1434): a label's word led over the notes, by a held finger (`listenLabelCarry`), by the stylus
  (`takeLabel`, `leadLabel`, `dropLabel`) or by a tap once «Перенести» asks (`moveLabel`, `labelTap`); posts `labelMoved` and changes no
  label. Where the word would go: `../label-carry.ts` (`barUnderWord`, `carriedPlace`). `page-lead.ts`: the command `lead`, the app's
  stylus on a word or an edge's ring, or a new place from anywhere (`what: "place"`; `PlaceLayer.lead`). Both scroll at the view's ends by `../edge-scroll.ts`. Tests:
  `tests/shared/label-carry.test.mjs`, `tests/pages/label-carry.mjs`.
- `page-tries.ts` (#1148; canvas B-38…B-40): the tries that stand in the piece: the dashed line round their bars and the plate with its two buttons, placed after every other
  sign (`page-phrases.ts`) and clear of the commas and what is printed. Tests: `page-tries`, `tests/pages/tries.mjs`.
- `page-labels.ts` (2.0 PR 8, «Метки приёмов» on the sheet): the signs of the labels of приёмы over the notes
  (`labelMarks`, each { onset, end, text, label, sign? }: one with a `sign` stands where it was led), never engraved: above the start of each labelled place the kit's
  `mtag` (the generated `--polka-icon-mtag` of `polka-tokens.css`, a mask in `score.css`) and the musician's words by hand in pencil, no frame and no fill (`span.label-sign`), placed by
  `label-signs.ts` `placeLabel` clear of what is printed on its system, the nearest of the signs to the notes (`page-phrase-places.ts` `engravedOn`,
  `startAnchor`, `systemRight`; cut with `page-phrase-elements.ts` `cutTo`). Its 44 pt target (`button.label-mark`, which the
  place layer leaves alone: `selection-place-layer.ts` `OWN_TARGETS`) posts `labelMark` with the place and the sign's
  box in the web view's points (`page-taps.ts`). Each drawing posts `labelSpots`, the targets in the document's pixels, for VoiceOver's elements. Placed anew before the phrases' signs each time they are drawn
  (`placeLabels`, which answers where they stand); hidden in concert mode, not by the layer `phrases`. The words and the spoken name are Swift's.
- `page-phrases.ts` (2.0 «Лист на пюпитре», the phrases on the sheet): the musician's phrases as signs by hand over the
  notes (`phraseMarks`), never engraved: a phrase's number right of its barline above the stave with its name beside
  (`span.phrase-sign.number`, `.name`), a breath comma at each phrase's end (`.comma`), a part's short stroke and, on the
  selected phrase alone (`select`'s `phrase`, `showSelectedPhrase`), the parts' letters (`.part`, `.letter`); a sign
  shifts right of a printed mark, stands over it where its bar has no room beside it, and over a label of its bar (`phrase-signs.ts` `placeSign`, `clearOf`;
  `page-sign-drawing.ts` `standOver`, `pressOver`: one drawing's placing and touch targets, the flags' too), and a name is cut before
  the next printed mark, the next sign or the system's end (`signEnds`); a tempo mark
  counts as high as its words (`tempoBoxes`). Their 44 pt targets
  (`button.phrase-mark`, `data-phrase`, `data-part`; `page-taps.ts` posts `phraseMark`/`partMark`). With `tool` (the
  pencil's boundary tool, B-17, `page-phrase-tool.ts`, which draws the boundaries, `drawBoundaries`, and runs the tool): a tap on the notes posts `phraseBoundary` at the nearest stop (`phraseToolTap`, a tap on
  a boundary removes it), a boundary dragged posts `phraseMoved` with the caption of the two phrases it makes
  (`listenPhraseTool`); the piece's last barline is a stop too, where the app says the piece ends (`phraseMarks`' `end`;
  `endOf`, the last bar being the one no measure starts after, `ScoreTimeline.measureAfter`): a boundary there closes
  the last phrase (E-phrase-end-1); the place layer is off meanwhile. With the cursor
  resting inside a phrase `page-phrase-divide.ts` shows «Разделить здесь» by it and the boundary it would set, dashed (`cursorRests`, told by
  `page-playheads.ts` `drawHeads`; `drawDivide`; the place is `phrase-signs.ts` `divideStop`; F-11, #1446), and `phraseToolTap` posts its touch as a boundary set.
  `page-place-names.ts` (F-18, F-25, #1433): `makePlaceNames`, the names of places that are no own phrase (`bookmarks`' `names`; `span.phrase-sign.place`), placed
  after the labels and before the numbers, which stand over them (`SignDrawing.under`); their targets (`button.place-mark`) post `placeMark`. Drawn again by `layout`, when the fonts load and when they show again after being hidden (`placePhrases`, by `layers` and `concert`); hidden by the layer `phrases` and in
  concert mode. One responsibility a module: `page-phrases.ts` takes the page's commands and draws the signs;
  `page-phrase-state.ts` is what the page was last told (`shown`, written by `page-phrases.ts` alone; `phraseToolOn`);
  `page-phrase-places.ts` where a sign stands (`sizes`, `startAnchor`, `endAnchor`, `endOf`, `noteLeft`, `engravedOn`, `printedOn` with the headings, `boxesOf`, `systemRight`,
  `systemBottom`, `stavesOn`, `pageOf`, `roomRound` the room to the systems over and under; reads the page, draws nothing); `page-phrase-elements.ts` the elements (`sign`, `button`, `moveTo`, `cutTo`);
  `page-phrase-tool.ts` the pencil's boundary tool (`drawBoundaries`, `phraseToolTap`, `listenPhraseTool`, `endDrag`).
- `page-rooms.ts` (#1253; PD-18): `openRooms`, called by `layout`: the engraved systems moved apart, whole and on their own lines, for the
  pages not read (`page-unread.ts`) and for the signs by hand; a page grows only by what it has no room for. `page-sign-room.ts` owns the signs'
  room: `measureSignRooms` after each drawing of them, `signsNeedRoom`, `signRoomsOn` the pages, `forgetSignRooms` on others; the pure rule is
  `../sign-room.ts`. `page-layout.ts` `layout` stands the systems and draws the signs, once more where they need other room; `roomForSigns` follows
  every command that draws signs (`page.ts` `overPaper`) and the drawing made once the fonts are there (`followFonts`), the notes in view kept
  (`keepTop`). Hidden signs keep their room. Tests: `sign-room`, `page-labels`, `tests/pages/sign-rows.mjs`.
- `page-place-offer.ts`: `placeOffer`, the system the shelf offers to take while no place is chosen, between two dashed brackets (PS-07),
  drawn again by `layout` (`drawPlaceOffer`).
- `page-kept-line.ts` (#1351): the line that keeps its height as the notes get another room (`keptLine`: the place's, else the
  cursor's) and the clean paper held over the pages for it (`holdOver`, `releaseOver`); `page-top.ts` uses both.
  `page-pair.ts`: `firstAt`, which of two pages side by side stays beside a panel, and both back.
  `page-motion.ts`: the notes on their way to a new size, never laid out on it. With a panel or the bars the app moves the whole view (Swift's `PolkaFrameMotion`):
  `leave` notes where the page of that line stands, `arrive` answers how it came once it is laid out in the new room. In any other room `moveFrom`
  shows a copy over the pages, which stay untouched. `motionOf("panel" | "reflow")`: the kit's time and curve, for whatever moves on the page.
  `overNotes` and `nowMoving` put what covers the notes over them, one motion at a time; `stopMoving` ends it (a finger, another view or room).
  All of it is done before the first frame in the new room: `page-layout.ts` `listenResize` watches an element of the room's size (`.room`),
  as WebKit tells `resize` a frame late.
- `page-lines-motion.ts` (#1500): the notes on their way to other lines, or the lines to other heights. `show` with `moves` leaves the old
  picture over the pages (`otherPages`), Swift tells the marks, and `arriveLines` brings the line worked on to its height (`page-kept-line.ts`
  `standLine`) and starts; `layoutInView` moves the lines of the same pages (`moveLines`), once those have all their marks. `page-lines-seen.ts` reads
  where the lines in view stand and cuts pictures of their pieces out of the old and the new pages; `page-lines-cursor.ts` leads the cursor
  over them by the sound; `page-lines-wait.ts` tells whether the musician moved the notes before `arriveLines` (`ownMove`: the page did); which piece goes where, and what fades: the pure `../lines-motion.ts`. While they move the page does not
  follow the music (`linesMove`). Tests: `lines-motion.test.mjs`, `tests/pages/lines-motion.mjs`.
- `page-travel.ts` (#1500): the sheet on its way to another place of the same notes. `travel(change)` lets `change` bring the view there at once
  and passes pictures of what was seen and of what is over it (`page-lines-seen.ts` `sheetBefore`), the cursor on them led by the sound; which way, how
  far and over which part of the screen (half a page ahead moves the top half alone): the pure `../sheet-travel.ts`. Turned again on the way it goes on
  from where it is; from any other motion, from the picture of it (`page-motion.ts` `freeze`). Through it go `turn`, a place gone to (`page-top.ts`
  `rideTo`, `goTo`), the page's own turns while it plays (`page-following.ts`); a finger, the map's frame and «Лентой» following the music scroll as before.
  `dissolve` shows one view through another. `page-view-change.ts` `changeView`: «Вид страницы», the line worked on at its height.
  `page-gone-to.ts`: the bar just gone to, marked for a moment (`.gone-to`). Tests: `sheet-travel.test.mjs`, `tests/pages/travel.mjs`.
- `page-foot.ts`: the room held under the notes (`holdView`, for a view that keeps its first system); it goes before a turn and a new
  layout (`releaseFoot`); while it is there the view scrolls within itself (`footHeld`, `viewTaller`).
- `page-sheet-view.ts`: what of the piece the sheet shows, told as `sheet` with every step of a scroll, a turn or a zoom (`reportSheet`, `forgetSheet`), and the sheet
  brought to a stretch (`showStretch`; zoomed in it answers where Swift is to scroll), by the pure rule `../sheet-stretch.ts`; `byHand` (`page-following.ts`)
  leaves the sheet to the hand until the next Play. Tests: `sheet-stretch.test.mjs`, `tests/pages/by-hand.mjs`.
- `page-whole-line.ts`: `wholeLine`, a system with everything engraved on it (its beams too, which a bar's `ink` leaves out),
  the phrases' numbers over it and the marks at its noteheads;
  `lineAround` and `topFor`, the system of a place and where the view's top goes for it, for every scroll to a place.
- `page-fall-sheet.ts` (behavior.md, 4.4.9): the sheet over «Падающие ноты»: which two lines stand there and how wide the sheet is (`fallLines`, `setFallSheet` by `pageView`'s
  `fall`, `fallHold` while a finger leads the panel's edge), by the pure rules of `../fall-sheet.ts`; `standUpper` and `followOnFallSheet` bring a line to the view's top, `fall` tells the app
  where the lanes stand while the cursor is scrolled away. Tests: `fall-sheet.test.mjs`, `tests/pages/fall-sheet.mjs`.
- `page-cut-line.ts` (BP-11): `onlyWholeLines`, told while the panels are away, and in sight-reading (`data-concert`): clean paper (`.cut-line`, a touch of it is
  `blank`) over the system the view's foot cuts, a column of pages at a time (the pure rule `../cut-line.ts`), laid by
  `layout` and once the notes rest, gone while they move (`listenCutLine`); `stepWithin`, how far a turn within a page goes
  then, either way; `page.ts` lays it anew after what draws signs over the systems (`overPaper`). Tests: `cut-line.test.mjs`, `tests/pages/cut-line.mjs`.
- `page-count.ts` (2.0 stage 3): «Счёт над нотами» (`count`): music-core's `rhythm.count` marks laid over the top staff
  at their ticks (`.count-mark`, the app's colour), placed again by `layout` (`placeCount`), none while
  sight-reading or over the notes hidden (`closing`, told by `page-closed.ts`); engraves nothing. With `top` («Начало страницы», TL-03) each
  page's first line and from each of the `changes` to its line's end; in «Лентой» the top line on the screen, which `showTopSystem`
  follows as the notes scroll: all are laid, the other lines' unseen (`data-waiting`). Tests: `page-count`, `tests/pages/count-where.mjs`.
- `page-margin-notes.ts` (B-67, #1305): the notes in words by their signs left of their system, and the open one's bars in a frame, drawn
  by `page-marks.ts`. Tests: `tests/pages/margin-notes.mjs`.
- `page-marks.ts`: the notes in words and highlights (`notes`), `layers`, `tint`, highlight bands.
- `page-checks.ts` (canvas PD-18, #1133): `checks`, what a PDF's reading left in doubt, as Swift's `ScoreDoubts` sends it.
  `page-doubts.ts` draws the doubtful bars over the notes (`drawDoubts`, by `layout` and after the phrases' and labels'
  signs, which a bar's number keeps clear of; `tapOnDoubt` posts `checkFlag`). `page-unread.ts` lays the pages not read among the
  systems (`unreadOn`, `layUnread`), which `page-rooms.ts` moves down as they are (nothing is engraved again), and `standingPages` of `page-layout.ts` is what holds after it, where `engravedPages` is as
  Verovio drew it; the pure rule is `../unread-room.ts` (`roomPlace`, `shifts`, `withRooms`); `tapOnUnread` posts
  `unreadPage`. A page with one is longer than the others of its row, so where a view ends is `page-turning.ts`'
  `viewReach` and `lowestTop` (measured by `page-view-reach.ts`), never the document's height. Tests: `page-doubts`, `unread-room`, `page-reach`.
- `page-versions.ts`: another version's or a draft's labels, numbers and seams (`performance`), tints, taken bars.
- `page-selection.ts`: the menu's stand-in, `SelectionLayer` and `PlaceLayer` (`selection`, `places`), `select`,
  the menu commands, `beats`, `clearLeft`, the grid and tuplets, the selection `away` while the pages turn
  (`selectionAway` by `besideView`, placed again on `onAheadChanged`, E-score-26); reports `menu`, `handles`.
- `page-colouring.ts`: the stylus' fill of bars (`fillBars`, a second `PlaceLayer`).
- `page-playheads.ts`: the sound's one cursor (17.12, kit «Курсор звука, место и что звучит»: `playheads`, `heads`,
  `grabs`, `press`; a red line across the staves taken by itself, `playheads.ts` `BLACK_CLASS`, its words while held from
  `PagePlayheads.words`; no second line held to the selection), the line of before the modes, `returnToPlayhead`, `heads`
  (the `Grip` with its top and bottom, the line's whole length) and `playheadAway`, playing or standing, again as the page
  scrolls (`reportPlayheadAway`, C-07); `grabs`' `takes` leaves the line to the stylus in Select with the stylus mode
  (`lineTakesHead`, `placesOn`, `input.stylus`, E-shelf-5), but not its head (`heads.onHead`, E-pagecursor-6): its press
  goes on to the place layer; a finger's tap on the
  strip goes there in Select (`grabs`' `tapped`).
- `page-cursor-head.ts`: `headRise`, how much higher the standing cursor's head is drawn over a tempo printed at its place
  (`playheads.ts` `raised`, E-pagecursor-10).
- `page-lead-bar.ts` (17.12, C-04): the bar before the place while «Такт до места» sounds it (`drawLeadBar`, from
  `PagePlayheads.lead`, drawn by `playheads`, and with every drawing of the musician's signs, a layout's too, by
  `placePhrases`): hatched, a dashed edge, its words in a clear spot by it (`../lead-label.ts`, kept until the pages, the
  signs or the bar change).
  Its marks, and the cursor's, are made by the one helper `playheads.ts` `overlayMark` (no press, not read out).
- `page-sounding.ts`: `playing` (notes sounding, following), `writing` (the stylus on the sheet: the page stands, and for the
  kit's two seconds after), the hand-scroll listener.
- `page-stylus.ts` (ST-01): `pressSign`, the sign under a stylus lifted where it came down; `onPaper`, whether a
  place is clear paper; `barAt`, the bar under the tip. `page-palm.ts`: `listenPalm`, before
  every other listener of the page, and `quietHand` (from `writing`): no touch of the hand is heard beside the stylus. Tests:
  `tests/shared/page-stylus.test.mjs`, `page-palm.test.mjs`.
- `page-taps.ts`: `mode`, `input`, `pen`; the click on the page (marks, bars, the beat under the modes); the click after a
  drag of the cursor is none, wherever it lands (`grabs.swallowsClick`, E-pagecursor-9). By the kit's
  gestures (`byKit`, `page-state.ts`) `tapOnSheet` asks `page-sheet.ts` `sheetOwner` whose the point is
  (`../sheet-taps.ts`): the notes post `place`, a short tap of the empty paper posts `blank` (`paperTap`, which the
  boundary tool asks too), which puts the panels away
  or back (Swift's `PolkaPanelsAway`), a narrow gap nothing; it never turns the page. A mouse's click goes by the finger's
  gestures where the place layer leaves it to the page: on the paper. A click on the
  black line's strip is on what lies beneath it, none after a drag of the line (`tapTarget`, E-shelf-5).
- `page-touch.ts` (E-touch-1): `touched`, a finger that slipped or was held, of which the browser makes no click: Swift's
  `SheetTouch` says it touched, and the page makes the click, unless a short tap's own was one or a gesture took the press
  (each `swallowsClick`); `listenLateClicks` takes the browser's click of such a finger away, so nothing acts twice. Test:
  `tests/pages/slipped-touch.mjs`.
- `page-pictures.ts`: engraved notes as PNG pictures, Verovio's SVG drawn on a canvas in the page's ink: `drawn` (for
  `outline`'s pages) and `excerptPicture` (the start of a place for a list's row, nothing under the notes;
  `PolkaExcerptImages`, checked in WebKit by `PolkaExcerptImagesTests`); `painted`, `canvasOf`, `pngOf`, `pageInk`, what both and
  the whole piece's picture are made with. It rejects with the reason.
- `page-whole-piece.ts` (brief 4.7.13, B-07; #1353): `wholePicture`, the lines of the pages shown, small in columns, as one
  picture, with where the bars and their time and the numbers printed over them (`numbers`, which a phrase's bracket goes round, #1361) lie in it (`wholePiece` of `../whole-piece.ts`): each page is drawn once, small,
  and its lines taken from it, each as high as its ink. Nothing is laid out for it and nothing of the page shown changes; the
  notes hidden on it are hidden there too (`page-closed.ts` `closeIn`). Swift's `PolkaWholePicture` asks. Tests:
  `whole-piece.test.mjs`, `tests/pages/whole-piece.mjs`, `PolkaWholePieceTests`.
- `page-rings.ts`: `highlight` (the places the app shows, a dashed frame on each system; it answers how many are to be seen; `placeRings` from `layout` and `closed`; tests: `tests/pages/shown-places.mjs`, `page-closed`). `page-navigation.ts`: `outline`, `showPage`, `showTick`,
  `firstTickOn`, `reveal`, `showStep` (a step of the stylus's taken back out of view), `placeAt`, `lineAt`, `standAt` (the bar the view
  began at back at its top once the notes stand on other lines; with `y`, a line at the height the PDF had it, #1352; `tests/pages/new-lines.mjs`).
- `page-ends.ts` (1.35, part 11): `showEnd`, the first screen of the piece or the last, for the stack read at sight in a row, and `atEnd`, told with `pages` as `end`. Test: `tests/pages/ends.mjs`.
- `page-concert.ts`: `concert` (concert mode, v1.7 e-7: `data-concert`, `Web/score.css` shows only the pages and marks).
- `page-notes-only.ts` (#1445): `notesOnly`, the eye closed: `data-notes-only`, by which `Web/score.css` hides all the app draws, handwriting, own digits and
  the hidden notes' covers aside; `openEyeForGesture`, a gesture that chooses opens it and tells the app `eyeOpened`. Tests: `page-notes-only.test.mjs`.
- `page-head-marks.ts` (2.0 stage 3; ADR 0039's note of 22 Dec 2026): the marks at noteheads as a layer over the
  pages, by named layer (`showHeadMarks`: "fingers", "names") and the ring round the note picked (`showHeadPick`);
  by `../head-marks.ts` and `../head-mark-room.ts`, engraving nothing: `placeOwnDigits` before the phrases' signs, which
  keep clear of them (`printedOn`), `placeMarks` the app's after them and the labels, all run by `placePhrases` in
  `page-phrases.ts`; `headMarkBoxes`, a system's marks, for `lineBox`. Tests: `head-marks`, `head-mark-room`, `page-fingering`.
- `page-fingering.ts`: `fingering` (the musician's `own` digits and the `suggested` ones, the `notes` a tap
  names, the note `picked`); `fingerNoteAt` (the notehead or digit within half a touch target, the stylus's 12), which
  `page-taps.ts` `tapOnFinger` posts as `finger`, followed. A guitar version's fingers are still Verovio's (`g.fing`). Test:
  `page-fingering`.
- `page-reading.ts` (2.0 stage 3, B-22, B-107): `noteNames` (the notes' names, a layer of the head marks).
- `page-signs.ts` (IN-31, B-107): `signFrame` (a frame round the sign of a kind in a bar, found by `../sign-frames.ts`: the kind's Verovio class and
  SMuFL glyph, a `dir`'s words, the way a hairpin opens, which bar line a repeat is, `showsSign`; a bracket over the bar,
  `isOver`; `placeSignFrame` from `layout`; `bringIntoView`, shared with `page-rings.ts`). `signs` (the signs of «Знаки»: a picture of each cut out of the engraved notes, PNG, and
  which a touch may mean from then on) and `tapOnSign` (posts `sign`, from `page-taps.ts`); the geometry in
  `../sign-places.ts` (`cutRound`, `signUnder`). `page-help-type.ts`: the size of what the app writes over the notes by
  the staff's height, never below the kit's smallest (`helpSize`, `betweenSize`; the names and the count).
  Tests: `sign-frames`, `sign-places`, `tests/pages/reading-help.mjs`.
- `page-closed.ts` (v1.18 «Сначала сам»): `closed` (the notes Swift's `ClosedNotes` hides, the stretch),
  drawn by `../closed-notes.ts` on the pages with what `show` read of them (`engravedPages`), again by `show`;
  `page-closed-state.ts` holds what was closed (`closing`, written by `closed` alone) and
  `isClosed`, which `page-head-marks.ts`, `page-fingering.ts`, `page-sounding.ts` (no closed note lit) and `page-rings.ts` (`placeRings`: the frame does not grow round them) read. Tests:
  `closed-notes`, `page-closed`.
- `page-differs.ts` (2.0 stage 3, brief 4.9.4): `differs` (the place's bars while its notes are open after a try,
  each with whether the musician marked it «сыграл иначе», and the word a marked one shows), drawn by `drawDiffers`
  from `layout` as a button under each bar's middle, below its ink, never over the notes; `tapOnDiffer`, which
  `page-taps.ts` posts as `differBar`; none in concert mode. Swift's `ClosedNotes` owns the marks. Test:
  `page-differs`.
- `page-chords.ts` (2.0 stage 3, brief 4.4.15, B-49): `chords` (the marks of «Аккорды по кругу» while it sounds: a
  chord's name over the bar where it is struck, «без имени» over a bar whose chord has none, the one sounding now
  told apart), at the bar's left, above its staves and its ink, or in the nearest clear spot by the bar
  (`../lead-label.ts` `spotByBar`; `placeChordsAmongSigns` from `placePhrases`, after every other sign); none in concert mode. Swift's `PolkaChordRound` owns them. `page-asked.ts` (NT-14, #1450): `asked` (the places of the assistant's question, a tint over their bars). `page-runs.ts`: `placeRuns`, the bands over
  stretches of bars both this and the trace draw. `page-trace.ts` (brief 4.3.16, B-106): `trace` (the stretches the
  musician worked at, while asked for), drawn by `placeTrace` from `layout` as one dotted line under each system a
  stretch touches, stretches that meet on a system joined; Swift's `PolkaWorkTrace` owns them. Neither posts a
  message: a touch of a stretch is the notes' own tap. Test: `page-chords`.
- `page-ink-hidden.ts`: `inkHidden` (v1.10: `data-ink-hidden` hides the pen's strokes, not deleted, while the notes shown
  are not the written ones, a guitar version or another key; Swift's `ScoreController.penRefusal`). Test: `page-ink-hidden`.
- `page-guitar.ts`: `guitar` (the guitar view, v1.9 и-1, ADR 0038): `data-guitar` (`Web/score.css` hides the marks written
  on the piano's notes and greys the chord names found, `harm.inferred`), the chord legend (`chord-legend.ts`) between the
  first page's title and its first system, «?» after the chords the engine is unsure of; in a guitar draft (и-4) the notes
  the player moved plum (`markMoved`, `moved`, class `guitar-moved`). `pieceNoteId`, the one reader of the
  tablature's ids (`tab-` and the piece note's id, `tab-c_` a group): `page-marks.ts` `tint` tints both copies of a note,
  `page-selection.ts` `noteIdOf` posts the piece's note as `picked` (none for a group); `standsFor` (a note itself, a
  tied note's later piece, its tablature copy) is what `tint` tints and `page-rings.ts` frames. v1.9 и-3: each chord name
  is numbered by its place among the answer's chords (`data-chord`, only when the pages hold every one, as the «?»);
  `tabNoteAt` and `chordNameAt` are what a tap finds, which `page-taps.ts` posts as `tabNote` (outside Select) and
  `chordName` (a mark, any mode), with the place, followed (`page-mark-place.ts`). Test: `page-guitar`.

Modules import each other in a loop (layout ↔ marks ↔ selection, playheads ↔ card); none uses an import while it
loads, and the objects with listeners are `let`s made by their `install…`.

## Tests

- The page scenarios `tests/contracts/page-scenarios/score-*.json` (`node tests/pages/run.mjs`, Chromium;
  `PageScenarioTests.swift`, WKWebView); `PencilTests`, `EraserTests` load `Web/score.html` on macOS.
- `tests/pages/paper.mjs`, run with them: a finger's touch of the empty paper at the edges of the app's narrow rooms (`score.css`:
  the body fills the room and is as wide as the row, so the paper under a short page is the page's).
- `tests/pages/endings.mjs`, run with them: a phrase's number and name keep off an ending's figure; at its two
  large sizes the words stand beside the figures, at the three small ones over them, watched for a change of height.
- `tests/pages/ink.mjs`, run with them: what the stylus wrote is seen in the kit's colours, and not while hidden.
- `tests/pages/head-marks.mjs`, run with them: names and digits at noteheads clear of notes, signs and each other;
  `tests/pages/round-chords.mjs`: the names of «Аккорды по кругу» likewise;
  `tests/pages/whole-piece.mjs`: the whole piece's picture, its lines whole in their columns and the hidden notes out of it.
- `score-page-contract.test.mjs`, `score-page-state.test.mjs`; the shared layers' own node tests.

## Rules not to break

- A module attaches nothing to the page when it loads: it may build detached elements (the menu's stand-in, the focus
  layer) and objects that listen to nothing yet (the playheads' marks and grabs), but appending to the page, adding a
  listener and making a layer that listens (`SelectionLayer`, `PlaceLayer`, `ScorePress`) happen only in its `install…`
  or `listen…`, called by `page.ts` in order. A new one goes into that order where it must run.
- Only `post` speaks to Swift. A new command or message: `page-contract.ts`, `score-page.json`, Swift's `PageCommand`
  or `PageEvent` in one pull request.
- A state field has one writer (its module); others read it or call the owner.
- Nothing here is shared with the roll page (`Web/roll.js`, still JavaScript: `roll.md`).
