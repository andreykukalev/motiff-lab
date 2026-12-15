# Code map: iPad `Insights/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Insights`.

## Files

`Circle`, `CircleDrawing`, `DnaBookmarks`, `DnaCards`, `DnaHarmony`, `DnaIntro`, `DnaLanes`, `DnaWork`, `DnaModel`, `DnaPlayhead`, `DnaPlaying`, `DnaScheme`,
`DnaSchemeCards`, `DnaScreen`, `FactRow`, `HarmonyMap`, `HarmonyReturns`, `HarmonyScheme`, `HarmonySchemeLayout`, `HarmonySchemeView`, `HowToPlay`, `InsightsController`, `InsightsModel`, `InsightsWords`, `InsightsStream`, `KeyCircleCard`, `PieceMemo`, `TryFirst`, `TryFirstMemory` (`.swift`).

- The piece map («Карта пьесы» since v1.15, Piece DNA before), one view over eleven files (split from `Dna.swift` in v0.10
  d-1, #723), and its harmony scheme (v1.19) over four more:
  - `DnaModel.swift`: `DnaMap`, the typed `dna` answer (form, ideas and their marks, keys, chords, closes, the
    circles, density, new material, register, dynamics, `barStarts`, `bar(_:)`, `fraction(of:)` and `tick(at:)` along the
    bar axis, `tick(at:)` on the roll's sixteenth grid, `dragGrid`; since v1.15 the metre `meter`, the chords the piece and
    each section are built on `mainChords`, `sectionHarmony` (with the progression it `stands` on), the harmony's moves `progressions` (`Progression`, `Passage`), «Сыграть сразу» `playNow`, the work strip `work` (`Work`, `Work.Place`, `main`) and the peak `peak`, a stretch of bars `span(_:_:)`, the `tempo` answer beside it, the
    counts `sectionCount`, `barCount`, `newBarCount`, `repeatsCounted`, `functionLetter`, `Key.name`; since v1.19 the
    harmony scheme `harmonyMap`, read typed through `FacadeAnswer.decode`). `DnaMap.read(piece:request:)` asks
    `dna` and `tempo` in one turn: the one way the map is read (`init?(answer:)` reads each part by its own private
    `init(json:)`, so no body passes SwiftLint's 80 lines), by `Marks/Bookmarks.swift` (`ContentsController.loadMap`:
    the memo and the form's sections for the Contents) and `Workspace/ScoreScreenReactions.swift` (`openDna`).
  - `DnaScreen.swift`: `DnaScreen`, what it is given (the map, the player, `showInScore`, `addBookmarks`, `ask`, `keyNote`: Insights' line
    while the notes show in another key, v1.10 E-key-16; `playNow`: «Сыграть сразу», the screen's `playFromMap`; `slowly`: a
    place's «Медленно», `slowlyAt`; `guitar`: a guitar version, E-map-11; `art`: the Reference's views the scheme's cards
    draw with, `Workspace/HarmonySchemeArt.swift`; the environment's `chordCard`, read as `sharedChordCard`, the app's one
    chord card, which Workspace gives the cover again), its view state, `body` (the scheme, «Знакомство», then «Другие
    ряды»: the summary, the closes, where the key, metre or tempo changes, the lanes and the idea cards, closed under a
    scheme, `schemeShown`, E-scheme-1) and the header (v0.10 d-2:
    Back, the title, the counts, Play or Stop, Add Structure bookmarks, Ask about the piece; what the last one did). The
    other files but `DnaPlayhead`, `HarmonyMap`, `HarmonyScheme`, `HarmonySchemeLayout` and `HarmonySchemeView` are
    extensions of it.
  - `HarmonyMap.swift` (v1.19 «Схема гармонии»): `HarmonyMap`, music-core's `harmonyMap` decoded whole (stretches, chords
    with their `card` for the app's one chord card, steps, moves, «По порядку», a descent's beads; `drawn` for a stretch
    with the same material), `HarmonyAnswer`.
  - `HarmonyScheme.swift`: `SchemeChoice` and the screen's rules in `enum HarmonyScheme` (`stretch`, `choice`, `strip`
    with each split part's share, `zoneColour`, `lit`, `matched` (a bead of another stretch's descent), `memo` (the piece
    memo with the stretch's key, whose heading is the scheme's line) and `headingSaid`, `sounding`, `step`, `cells`,
    `cell`, `keys` (`Keys`, a hand as written in ink; Platform's `KeyArc`), `form` (a chord's forms on the keys), `words`
    (a stretch's words with or without its letter), `said`; `HarmonySchemeTests` on `HarmonyMapFixture`, music-core's
    real answers).
  - `HarmonySchemeLayout.swift`: where the scheme's nodes, arrows and beads stand, a pure function of a stretch and the
    room (zones as columns; discs' areas by bars, the main two on one line, the bridge between them, a row above and one
    below with the pair heard most side by side; arrows bent apart and clear of nodes, their counts clear of them; a descent from home to
    where it arrives in tension, its beads by their lowest note, its way home under them, a bead named where the reader's
    text size leaves room, `Metrics.glyph`; `fitted`, `hit`; `Cache`, the layout kept while the stretch and the room stay,
    so a tick while playing lays nothing out; `HarmonySchemeLayoutTests` on every real stretch in seven rooms).
  - `HarmonySchemeView.swift`: `HarmonySchemeView`, the scheme drawn from the layout (zones, arrows on a `Canvas`, nodes,
    beads, counts, the choice and the playing path in cobalt, VoiceOver's nodes, steps in words and beads, each framed
    where it stands), `HarmonyOrderRow`, «По порядку», and `SchemeStroke`, their lines from the kit's tokens.
  - `DnaScheme.swift`: the scheme block at the top of the map (`scheme`: the sentence, the key · metre · tempo line, the
    form strip, the scheme and its card side by side in landscape, «По порядку», «Сыграть раздел» with the map's one
    «Играть вместе»; `onChordTapped`, the one way a chord is chosen, and `show`, every choice's card from its start).
  - `DnaSchemeCards.swift`: `SchemeArt` (the Reference's views handed in) and the card beside the scheme (`schemeCard`: a
    move's name, chords, notes, keys, words, «Послушать», «Сыграть самому», «В нотах»; a chord's: the app's one chord card,
    Reference's `ChordGlance` from `chordCard`, then its pull, its forms one by one on the keys, where and «Послушать»,
    E-scheme-17; a bead's).
  - `DnaIntro.swift` (v1.15 plan item 4; v1.19 the key, metre, harmony and form points gone to the scheme): «Знакомство»
    under the scheme (`intro`: the work strip, «Сыграть сразу» (`playNowBlock`; `togetherSwitch`, the map's one «Играть
    вместе», here only where no scheme shows), the opening; a place by its role first, its bars after it small,
    `DnaIntro.placed`, E-map-13), and under «Другие ряды» the closes into their bars (`cadencesPoint`) and where the key,
    metre or tempo changes (`changesPoint`), lists cut at three with «ещё N», `introOpen`; its rules in `enum DnaIntro`
    (`entries`, `label`, `firstSection`, `mainIdea`, `originalBars`, `bassName`, `changes`, `shown`, `placed`, `opening`,
    `small`; `DnaIntroTests`).
  - `DnaWork.swift` (v1.15 «Полоса работы», map-extras): the work strip, the first row of «Знакомство» on the bar axis
    (`work`: a cell per bar, new or repeated, one tone for notes heard; the form's letters; the main places numbered over
    brackets, smaller ones as dots; the peak; music-core's verdict, a row per main place with «В нотах» and «Медленно»,
    the smaller places, caveats and «Как посчитано»; places left out on a guitar version); its geometry in `enum DnaWork`
    (`cells`, `letters`, `spread`, a place's `row` and `said` by its role; `DnaIntroTests`). Every word is music-core's `dna`
    "work"; `Work.Place.place` (the role, «Середина раздела B») is also what the doors lane's «Работа:» line names.
  - `DnaLanes.swift`: the lanes on the bar axis (`lanes`, `row`, `x`), under «Другие ряды», the playhead over them; `MarkShape`, `Arc`.
  - `DnaPlayhead.swift`: `DnaPlayhead`, the player's position always shown, its handle on top drawn as the roll's
    marker and dragged as the roll's black playhead (`PlayheadGesture` through `Player.handle`, T14–T16); VoiceOver
    puts it down a bar on (`place`).
  - `DnaHarmony.swift`: the harmony rows (`chordRow`, `degreeRow`, `functionRow`, `cadenceRow`), their switches
    (`DeviceSettings`), and the card at the corner (`pop`): a section's circle of fifths, or a tapped close.
  - `DnaCards.swift`: a card per idea (`hearButton`, by its icon or with its words: Hear, In the score, In Insights).
  - `DnaPlaying.swift`: `tap`, `hear`, `hearOnce`, `playFromPlayhead` (the header's Play, from where the
    player is), `playheadTaken` (a passage the map plays gives way), `stop`, `handsGivenBack` (after «Сыграть раздел»
    with «Играть вместе», E-scheme-8), `leave`, over `Player.setLoop` and
    `toggle`; `DnaPlaying`, which button reads Stop (`DnaPlayingTests`).
- `PieceMemo.swift` (v1.15 plan item 3): `MapTempo` (the `tempo` answer), `PieceMemo` (the key, metre, tempo, the main
  progressions or else the main chords, form and music-core's work line in words, the work line left out on a guitar version) and `PieceMemoView`, the memo atop the Contents (`Marks/Bookmarks.swift`) with «Вся карта».
- `DnaBookmarks.swift`: what Piece DNA's «Добавить закладки «Структура»» did, in words (how many, or that every section
  has one, and where; nothing when the call failed).
- The Insights stream, cut from `Insights.swift` in v1.6 i-12 (W2.12; behaviour unchanged apart from E-insights-1 to 3):
  - `InsightsModel.swift`: `Fact` (with `Place`, `Try`) and `Understanding`, the typed `understand` answer (Main,
    the lenses in the stream's order, a lens's facts under Details); `KeptIdea` (`ideas`, v1.6 i-18) and its `Shown`.
    `Fact.Place` is also read by `Circle.swift`
    (`KeyCircle`; its drawing `CircleDrawing.swift` since v2.0 stage 0), `Roll/RollController.highlight`, `Workspace/ScoreController` and
    `ScorePageLayout` (the rings); `Understanding` by `FacadeTests` and `PencilTests`.
  - `InsightsController.swift`: the stream's state and rules (below), its music-core calls (`understand`, `circle`,
    `try` then `playback` of `inPlace`, `idea.keep`, `variation.clear`, `ideas`), and the callbacks `ScoreWorkspace.wire()`
    hands in (`placeChosen`, `variationReady`, `variationLeft`, `scaleReady`, `scaleStop`; `ideaKept`: phrases read again).
    Since v1.9 и-3 the guitar version's facts (`guitar`, `showGuitar`, told by the workspace from `GuitarViewModel`):
    the «Гитара» lens (`Fact.guitarLens`, `Fact(placed:lens:)`), offered by `lenses`, listed by `guitarShown`; since
    v1.10 a fingering suggestion's facts the same way (`fingering`, `showFingering`, `Fact.fingeringLens`,
    `fingeringShown`, the stream's «Как подобрана аппликатура», `placedGroup`); under its
    facts the trials (v1.9 и-4), a view the workspace hands in (`InsightsStream.trials`, `Workspace/GuitarTrials.swift`).
  - `InsightsStream.swift`: the stream («Границы фраз изменились» with «Привязать заново» while anchors match no phrase,
    the ideas on the selection's phrases, the chips in a row that scrolls to the sheet's edges, the chosen one in view,
    `filterRow`, E-insights-9; a step's refusal, Main, «Как сделана гитарная версия», Details by lens; the sheet hands
    in its `margins`); `FactRow.swift`: a
    fact's row with `TryRow` and `TrialRow`; `KeyCircleCard.swift`: the circle in a row.
  - `HowToPlay.swift` (v1.15 plan item 2, v1.16 items 1–3): the lens «Как сыграть» (`HowToPlay.lens`, first among the
    chips once the selection is read), its rules over music-core's facts (`figures`: `character.figures`, «Из каких
    кусков»; `recurrences`, `texture`; `work`: `character.work`, «Где трудно», which replaced «Прыжки» (`leaps`, its 1.15
    name, kept for the 1.15 UX baseline); figures and work piano only; `simpler`: «Упростить» where a fact offers it) and
    over `Understanding.signs` («Как читать эти знаки», six and «Ещё N»), `HowToPlay.Actions` (what the screen does: a
    hand alone, «Аппликатура», the ramp, a place selected and looped slowly (`slowlyAt`), Focus with the roll, built by
    `Workspace/ScoreScreenPanels.howToPlay`) and `HowToPlayRows`, shown by the stream while filtered to it. The signs are
    read in the key shown (`InsightsController.rereadInKeyShown`, on a key change). A place's line, `PlaceLine`
    (`FactRow.swift`), is shared with the returns' row; «Сначала проще», `SimplerButton`, with «Сам».
  - `TryFirst.swift` (v1.18 «Сначала сам», plan items 1, 3, 4, 6): the lens «Сам» (`TryFirst.lens`, first among the chips
    while the door has closed the notes: `InsightsController.closedShown`, the workspace's `ClosedNotes`), its rules over
    music-core's `Understanding.tryFirst` (understand's "tryFirst", not one of the facts; read again in the key shown):
    `hints` (the ladder, a hint music-core cannot answer left out), `part` (what a hint draws on the closed notes),
    `words`; `TryFirst.Actions` (built by `Workspace/ScoreScreenPanels.tryFirst`: the selection or a hand looped, the
    ramp, «Открыть ноты» passing the door through `DoorPath`, «Закрыть снова», «Здесь было иначе» the Pen's amber colour
    bars, «В ролле» the roll's drawer) and `TryFirstRows`, shown by the stream while filtered to it, with `TryFirstTop`
    (the hands closed and «Открыть ноты», then the check) pinned above the stream by `InsightsSheet.tryFirstTop`, as
    `HearingSwitch` is, so it is in view without scrolling (plan items 5, 6); the hints opened are
    `TryFirstMemory`'s (on this iPad only, by the project, its id else its file's whole path, and the span, in the device's
    settings; for the visit on a view shown over the piece; loaded with the path, the workspace's `loadPath`). «Ритм»
    (the lead's decision 14) draws nothing on the notes: `InsightsController.rhythm` reads music-core's `tryFirst.rhythm`
    (`TryFirst.Rhythm`, a line per hand closed), engraved by the Reference's `ReferenceNotation` in `TryFirstRows`'
    `RhythmLine`.
  - `HarmonyReturns.swift` (v1.17 plan item 1): `HarmonyReturnsRow`, «Где ещё звучит эта гармония» after Main
    (`InsightsController.returnsShown`: all lenses or «Гармония»), music-core's `Understanding.returns` (understand's
    "returns", not one of the facts), each place with «Показать в нотах», «Слушать подряд» (`hearInTurn`: the workspace's
    `Playback/PlacesInTurn` through `placesInTurn`/`placesInTurnStop`; the place sounding, `inTurn`, ringed by
    `inTurnChanged`); read again in the key shown with the signs (`rereadInKeyShown`).
  - The sheet around it is the screen's: `Workspace/InsightsSheet.swift` (its head, `HearingSwitch`, the assistant's
    foot), beside `Workspace/HearingSwitch.swift`, which Expand's bar shares. `FlowLayout` is in Platform.

## The contract others may rely on

The piece map opens only by `ScoreScreenContent.openDna()` (`Workspace/ScoreScreenReactions.swift`; the piece door,
«Знакомство», the Contents' memo). «Знакомство»'s counts: `DnaMap.sectionCount`, `barCount`, `newBarCount` (said only where `repeatsCounted`: never for notes heard), and the places of work `DnaMap.work?.main` (in time order, each named by `place`, its role in the form; its bars where empty). A way tried with
no fact (`InsightsController.tryWay(_:)`, the map's «Сыграть сразу») has `Trial.factId` empty, stands at the stream's top
(`trialFilteredOut`) and is kept with no `factId`. The stream opens on a lens by `InsightsController.show(lens:)`, which
sets it and never puts it away (the doors lane's «Как сыграть»: `show(lens: HowToPlay.lens)`; «Сам»: `TryFirst.lens`).

## The state it owns

`InsightsController`: what music-core understood and for which selection, the guitar version's facts (E-guitar-21), the lens filtered to (`filter`), the lenses
opened under Details (`fold`), Evidence, the fact or place chosen, the open Try rows, the trial and the way being made,
the circle and its row, the ideas kept (`ideas`: read by `load`, each Keep, and `loadIdeas` on the workspace's
`phraseAnchorsChanged`, sheet open or not; none on a view only shown, `keepsIdeas`), and whether the scale sounds (`hearingAloneChanged`, the player's, which the workspace follows).
Each is written only by its methods; the views read the rules (`mainShown`, `detailsShown`, `opens`,
`trialFilteredOut`, `shows`, `opensCircle`, `ideasShown`: an idea on the phrase of its anchor, else by its bars, E-insights-6). Rules not to break: a variation belongs to the passage it was tried on
(`load` and `leave` count a `generation`; a way still being made when it moves on is left, sheet open or not,
E-insights-2); one Try (`starting`) and one Keep (`keeping`, E-insights-3) at a time; a step's refusal shows over the
facts until the next step (E-insights-1); another selection drops the facts shown before it is read (E-insights-8);
Piece DNA opens once while its map is worked out (`dnaOpening`, E-dna-1), from the shelf's «Карта пьесы» or the
Contents' «Вся карта», with a plain Back (v1.15 doors: no longer in More). `DnaScreen`: its own view state only (`@State`, written
by its extensions); the playback state is the `Player`'s, the harmony rows' switches `DeviceSettings`'. The rest: not
recorded yet.

## Baseline entries that protect it

UX baseline: `INS-01`, `PHR-08`; the protected harness reads `workspace.insights.chosen` and calls
`factChosen(InsightsController.Choice?)` (`tests/ipad/Baseline/WorkspaceSession.swift`), so both names stay. Quality
ratchet: `InsightsController.swift`'s two Playback edges (the piece with the variation in place for the player); none for
size since i-12 nor Piece DNA's since d-1. Tests: `InsightsControllerTests` (the stream's rules, E-insights-1 to 3 and 8), `PhraseAnchorsTests` (i-18),
`FacadeTests.testInsightsListMusicCoresFactsByLens`,
`FacadeTests.testPieceDnaReadsTheFormKeyHarmonyDensityAndTheIdeasFound` (`DnaMap`), `DnaPlayingTests`,
`DnaBookmarksTests`, `DnaPlayheadTests` (`fraction`, `tick(at:)`), `GuitarInsightsTests` (the «Гитара» group),
`DnaIntroTests` (v1.15: the rules over a map, and the map read through music-core), `HowToPlayTests`, `PlacesInTurnTests`, `TryFirstTests` (v1.18).
