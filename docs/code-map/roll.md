# Code map: the piano roll (`src/shared/Scripts/roll`, the iPad's drawer)

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `RollDrawer` (`.swift`) are gone with it. What is said of them is history; the kept files' entries stand.

**Status (2026-11-26):** live in the iPad's drawer; the web's Blazor host is archived (ADR 0032).

One roll for the web and the iPad: `piano-roll.ts` on canvas, driven by Blazor on the web and by `src/ipad/App/Web/roll.js`
(`window.roll`, messages to Swift) on the iPad. Tests: `tests/shared/roll-*.test.mjs` (node, compiled modules);
`roll-paint.test.mjs` (C6) keeps what `PianoRoll` draws and posts over a fake page (`ROLL_PAINT_WRITE=1` rewrites it).
The page as a whole: the page scenarios `tests/contracts/page-scenarios/roll-*.json` (SEL-01..03, PLAY-02, ROLL-01),
run on `roll.html` in Chromium (`node tests/pages/run.mjs`) and the app's WKWebView (`PageScenarioTests.swift`);
the handles are drawn on the canvas, so they check what the roll posts.

## Modules

- `piano-roll.ts`: `PianoRoll` (baselined): the composition behind the port (RollApi): the API, the state shown, `draw`
  (scene and frame to the painter, then the gestures' layers and the playhead), the floating zoom; it hands its
  collaborators narrow hosts (`editorHost`, `inputHost`).
- `roll-viewport.ts`: `RollViewport` owns zoom, view, glide, following and Expand's passage (`xOf`, `tickAtX`,
  `ticksAcross` for any distance across, `timeFrame` for draw() and the bar numbers, `yOf`, `pitchAt`, `zoom*`,
  `axisZoom` for OnRollZoom, `follow`, `bind`); reads the roll via `ViewportHost`, rules from `roll-view.ts` and
  `roll-zoom.ts`. `TICKS_PER_QUARTER` comes from `score/score-timeline.ts` alone.
- `roll-painter.ts` (`RollPainter.paint`: grid, layers, notes, tags, Check flags with `checkPlaces`; `drawPlayheadLine`),
  `roll-keys-draw.ts` (the keys down the left, the keyboard, `keyAt`), `roll-palette.ts` (the tokens read once per theme:
  `palette`, `measures`, written only by `readPalette`).
- `roll-rhythm.ts` (2.0 stage 3): `RollRhythm`, the rhythm of two hands as one strip (brief 4.4.13, B-42), shown in the
  roll's page in place of the roll (`window.roll.rhythm`): music-core's `rhythm.hands` laid out in rows of bars
  (`rhythmRows`, `xOfTick`, `tickAt`, pure) and drawn on one canvas, the right hand `ink`, the left `brass` with a line
  along each stroke, the beats between, a bridge where the hands meet, the cursor in `playhead`; a tap posts `seek`.
  Since the same stage the palette reads the kit «Полка»'s tokens (`--polka-*`, `polka-tokens.css` in roll.html) and
  has `playhead`; the lanes are ink, brass, then the kit's quiet colours.
- `roll-legend.ts`: `RollLegend`, the legend's element and its swatches (`show`).
- `roll-editor.ts`: `RollEditor`, the note editor (testing item 15): its tool, the note picked, the notes a box took,
  a note dragged or lengthened on the sixteenth grid, a finger's tap that waits to be lifted, its keys; posts the
  `OnRollNote*` calls and `OnRollNotesPicked`. The painter reads `placed` and `picked`.
- The input router and its gestures (`roll-input.ts`, `roll-press.ts`, the place and the strips' gestures):
  [`roll-input.md`](roll-input.md).
- `roll-model.ts`: notes and bars from music-core's packed payload; `noteAt`, `inRange`, `grid`; `lanes`, a voice by
  music-core's name where its `names.voices` gives one (`trackVoiceNamed`, v1.5 #330), else by its number.
- `roll-modes.ts`: what a press begins under the bar's tool (`gestureFor`, `selectsOnRoll`, `navigatesOnRoll`), the
  Edit notes box (`notesInBox`, overlap rule), the one playhead.
- `roll-view.ts`, `roll-zoom.ts`, `roll-playhead.ts`, `roll-head-drag.ts`, `roll-strips.ts`: view and zoom rules, playhead, lanes.

## Not reached by the iPad's roll (W0.6, 2026-11-16, kept)

- The Blazor host's members: `loadKept`, `setNamesKept`, `setChecks`, `pointAt`, `setSelection`, `setPhrases`,
  `setFilter`, `setVariation`, `clearVariation`, `setGhosts`, `setAudible`, `dispose`; `HAND_NONE`, `fitZoom`, `fitRow`,
  `ticksIn`, `narrowedPicks`, `RollPlaceGesture.active`.
- roll.js sets touch reading and axis zoom at load, so their off sides are the web's (`zoomBy`, `reportZoom`,
  `onDocumentPointerUp`; `RollInputRouter.pointerUp`); the rules before the modes and `!placeOn` run only before Swift's
  first `input` (`setRules`, `heldModel`, `modelChanged`, `drawPlace`; `RollInputRouter.pressBarNumbers`, `stripHost`).

## iPad

- `Web/roll.js`: `window.roll`, the 17 host calls (`load`, `selection`, `input`, `edit`, `zoom`, `frame`, `rhythm`, …), and the 13
  messages (`range`, `span`, `notes`, `moveBegan`, `moved`, `edit`, `seek`, `drag`, `zoom`, …) it posts from PianoRoll's
  host callbacks (15 passed on; `OnRollCheckPicked`, `OnRollNotesPicked`, `OnRollPlace`, `OnRollSelection` dropped, the
  web's). The contract: `tests/contracts/roll-page.json` (names, each argument's and message's fields, the answers),
  checked against roll.js by `tests/shared/roll-page-contract.test.mjs` and against Swift by `RollPageContractTests`.
- `Platform/RollPage.swift` (B7): the one place that builds a call (`RollCommand`, `RollPage`);
  `Platform/RollEvent.swift`: the one place that decodes a message
  (`RollEvent`, `RollRange`, `RollZoom`, `RollSpan`, `RollNotesPick`, `RollNoteEdit`); `drag` goes on to Playback's
  `PlayheadGesture`. `load` takes music-core's `roll` answer typed (`RollAnswer`, read by `PieceCore.roll`; fixture
  `tests/contracts/facade-answers/roll.json`) and passes every field on (`RollAnswer.argument`). `RollController.swift`:
  the web view, `received` → callbacks; `RollHolder.swift`: the web view's place on screen; `RollPlace.swift`, `RollTools.swift`, `RollDrawer.swift`:
  [`ipad/roll.md`](ipad/roll.md); wiring in `ScoreWorkspace.wire()`.

## Rules not to break

- With the host's place selection off (`setPlaceSelection`; always on the web, which passes no `place`), Select is as
  in 0.6.1. Its old switch `experimental.placeSelection` is gone (v0.7).
- The roll never changes a selection by itself: it sends picks and spans; Swift's ScoreController owns the selection.
- Moving picked notes is the note editor's draft (`corrections.*`); nothing new is saved in the project file.
- In Navigate the stylus moves the roll; in Edit notes a tap on empty space adds a note; a finger beside a stylus moves it.
- With the lanes the stylus in Select takes the playhead by its handle in the strip alone and draws a frame down its line
  (`lineTakesHead` in `playback/playhead-drag.ts`, the score's black line's rule too, `laneHeadAt`'s `line`, Andrei
  2026-11-17, `roll-sel-on-playhead`); a finger, Navigate and the Pencil
  without the stylus mode (`placeStylus` false, «Только Apple Pencil» off) take it down the line too.
