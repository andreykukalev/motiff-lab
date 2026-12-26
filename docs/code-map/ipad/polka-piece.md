# Code map: iPad `Workspace/PolkaPiece/` (the piece screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaPiece`. Version 2.0's piece screen (0041, stage 1), built of the kit
([polka-kit](polka-kit.md)) on the kept layer (`docs/v20-kept-layer.md`). Since the cutover it is the app's only piece screen.

## Files

- What the recording's screen shares with this one (the frame, the top bar, the panel, «Ещё», the notice, the
  materials' button, the speed) is in [polka-shared](polka-shared.md); this folder may use the recording's screen,
  never the library's or the intake's (`dependencies`).
- The way in: the library of «Полка» opens the piece on this screen and its «Библиотека» comes back to it
  ([polka-library](polka-library.md), `PolkaLibraryRoot`, which also passes `-ml-polka-panel`'s sample panel).
- `PolkaPieceSession.swift`: the open piece's `ScoreController` (`mode: .select`, one web view while
  the piece is open, `Web/score.html`) and `Player`, wired as the playback model asks (`wire`: a tap sets the
  sound's position, the place is what plays, the page's one cursor follows: `syncPlayheads` sends what sounds, the bar
  before the place while it sounds (`PlayheadsShown.lead`) and the held cursor's words, `heldWords`); the one cursor (17.12, C-03): the model gets how the
  place changed (`placeChange` of `SelectionModel.changed`), a new place or one cleared is told by no notice, only to VoiceOver
  (`playRangeChanged`, `placeLeft`), and handed to `wayBack`; `bringPlaceBack` takes back an edge or an added bar; a notice whose way back would
  take back another step goes as the place changes (`Notice.made`); the notice over the shelf (`show`, kept by `told`, the shared `PolkaTold`, which the notices' view observes), «Такт до места»'s
  switch (`leadBar`, `toggleLeadBar`, beside its one writer), the words of a place for every panel (`address(of:)`), the bar moves that stand for the gestures (`moveEdge` by the rule `PolkaPlaceEdge.moved`,
  `moveSound`, `chooseSoundBar`, `chooseBar`: a new place as a double tap makes it, `turn`), the probe's ` tick= loop=
  playing= sounds=` (`ScreensProbe.sound`, Debug), the
  stretch in view for the strip, the strip's opening (`strip`, the shared `PolkaStripModel`: the session tells it of the
  piece opened with own phrases, a jump from the strip, `jump(to:)`, the cursor out of sight, Play and a place chosen), and the player's state the shelf shows (`ready`, `repeating`, `hands`, `handsApart`;
  the shelf does not observe the player's position reports).
- `PolkaPlaceEdge.swift`: `PolkaPlaceEdge.moved`, where an edge of the place goes by whole bars (`moveEdge`).
- `PolkaWayBack.swift` (#1418): `PolkaWayBack` (`session.wayBack`), the one owner of the place left and all that stood with it (`Stood`: place, cursor,
  repeat, hand, speed, «+1 перед местом»): `Way`, the pure rule of where the way leads through a chain of places (`leave`, `leads`); told by the
  session (`left(by:)`, `leftForStart`, `chose`, `takeBack` for the palm); `go` (the button), then `arrives` and `bring` as the place is back.
  Ends with the screen, never in the file. Its readers: `PolkaPieceShelfBack.swift` (the button and its words, or the hidden notes' hints; the kit's
  `PolkaShelfBackButton`), the empty frame on `PolkaPieceTrack`. Tests `PolkaWayBackTests.swift`.
- `PolkaCursorReturn.swift`: `PolkaCursorReturn`, a value `wayBack.cursor` holds: the cursor handed to the next change of the place
  (`bringBack(to:)`, `takeReturning`) and the last tap on the notes (`tapped`, `forgetTap`), which a double
  tap's new place goes back before (`before`, the pure rule `cursorBefore`, `doubleTapAnswer`); whether a touch of the
  sheet moved the cursor (`stands`, `placed`, `moved`).
- `PolkaPalm.swift`: `PolkaPalm`, the cursor beside the stylus: held by a touch (`leads`), and put back with the place the
  palm chose (`cursorStands`, for `PalmTouches`).
- `PolkaPiecePhrases.swift`: `PolkaPiecePhrases`, the musician's phrases on the screen, a type of its own that the
  session holds as `phrases` and serves through `PolkaPhrasesHost` (`playing`, `play`, `show`, `closeNotice`); the one
  owner of where the strip last jumped (`jumpedTo`, `jumped(to:)`, `jumpedAway` while that has the cursor out of sight), the pencil's first-open line (`pencilHint`) and
  the pictures of the phrases' starts (`excerpts`). `place` (the own phrase or part the place is), `cue` (what the
  open strip offers, `PolkaPhraseCue`), `words(of:titled:)` (`PlaceName`), `choose`, `showInNotes`, `listen`,
  `split`, `name`, `editBoundary`, `undoEdit`, each edit told with
  «Отменить» (`wire` takes `PhraseSignsModel.boundaryEdited`), `setPencil`, `offerPencilHint`, `closePencilHint`,
  `endPencilHint`. The phrases, their edits and their Undo stay `SelectionModel`'s through `ScoreController.phraseSigns`.
- `PolkaPhraseCue.swift`: `PolkaPhraseCue`, the pure rule of what the open strip offers of the phrases (`of`), `splitWords`, `partsLost`.
- `PolkaStripOffer.swift`: `PolkaStripOffer`, the pure rule of the open strip's one action by why it is open (`of`: «С
  начала пьесы», «Выбрать фразу N» or «Выбрать строку N–M» for «Место не выбрано», else the phrases'
  cue); `PolkaStripOffers`, which the session holds as `offers`: the three owners below, made and wired in one place.
- `PolkaPieceObservation.swift`: `PolkaPieceObservation` (`offers.observation`, #1131, B-01, B-02), the one observation at a
  piece's first opening, music-core's `beginning`: `offer` (once for a piece, `ViewStates.observationKey`; where it shows the
  pencil's line waits), `show` (its places ringed, `ScoreController.highlight`), `close`, `marks` (whether the rings are its own:
  PolkaPanelsFollow); `PolkaObservationSwitch`, its switch for every piece, in «Ещё»; `PolkaObservationOnLine`, at the end of the
  thin strip's line (`PolkaPieceLine`), a `PolkaNotice` with `dismiss`.
- `PolkaPieceAsLeft.swift`: `PolkaPieceAsLeft` (`offers.asLeft`), a piece opened as it was left (F-08, F-13; Andrei's
  answer 5 of 23.12), the one owner of how it was left while it stands so (`left`): `resume` (the place, the repeat, the speed,
  the hand and the cursor back in silence; a place the notes no longer hold is told), `opened` (the strip), `toStart` (through `PolkaAsLeftHost`,
  whose `leavesForStart` keeps the way back), `ends`.
- `PolkaPlaceAtCursor.swift`: `PolkaPlaceAtCursor` (`phrases.atCursor`), the one owner of what may be taken in work with
  no place chosen (PS-03, PS-07): `found`, the own phrase the cursor stands in, else `line(at:bars:beats:)`, the pure rule
  of the system with the cursor from the page's `frames` (`PolkaPieceBarFrame.all`), read once for each layout. It
  follows the cursor also while the piece sounds and publishes only at a phrase's or a line's edge; at rest while a place
  is chosen. Its readers: the shelf's middle, the strip's offer, «Место не выбрано» of the panels, the arrows.
- `PolkaPhraseArrows.swift`: `PolkaPhraseArrows` (`phrases.arrows`), where the shelf's two arrows lead (`before`, `after`:
  `Leads`), by music-core's `phrases.neighbour`, asked as the place, the phrases or the phrase at the cursor change; `go`
  chooses it, or tells why there is none; `choosing` tells the hidden notes to come along (`PolkaHiddenNotes.carries`).
- `PolkaPieceLeafing.swift`: `PolkaPieceLeafing` (`phrases.leafing`), «Стр. | Фразы» (IN-19…IN-21; E-leaf-1 to 11): the one owner of what the arrows
  step by (`by`; `chosen`, kept in `ViewStates.leafing`; `choosable` with own phrases), the page each arrow brings (`next`) and where each page
  starts (`starts`, asked of the page once a layout); `PolkaPieceSession.turn(toPage:)` turns it. `PolkaPieceLeafToggle.swift`: the choice at
  the thin line's left (`ml-leaf-pages`, `ml-leaf-phrases`). Tests: `PolkaPieceLeafingTests`.
- `PolkaNoPlaceOffer.swift`: `PolkaNoPlaceOffer` (`offers.noPlace`), «Место не выбрано» (PS-07; answer 6 of 23.12): whether
  the strip offers what `PolkaPlaceAtCursor` found (`offer`): `ask` (the shelf's «Повтор» with no place: the strip, or a
  notice while a panel is open), a line's edges drawn by the page's `placeOffer`; `choose`, the shelf's dashed frame too.
- `PolkaPiecePlaying.swift`: the shelf's playing: «Повтор» (`PlaybackModel` Цикл; with no place dimmed, its touch `PolkaNoPlaceOffer.ask`), «Такт до места» (what sounds,
  `whatSounds`/`sounding`, the place with the bar before it, handed to the model as its selection; the place unchanged),
  «Добавить такт N» (`growth`, `addBar`, a press at a time, `addingBar`; `tellAdded`: one bar at the place's end, refused
  at the piece's end and at `ScoreSelection.mostBars`, told with «Убрать такт N»), `soundWaits`, the ramp (`TempoSetting`, `Player.startRamp`), and their notices (the ramp's
  steps and its stop).
- `PolkaPieceReading.swift`: the reading: the pinch's zoom (KVO on the web view's `zoomScale`) and «Обычный размер»,
  «Вернуться к курсору» (`returnToPlay`), «Тактов в строке» and «Ровные | Плотные» ([`workspace-lines.md`](workspace-lines.md), engraved again at the place in view), half a page
  turned (`ScoreController.aheadArea`), sight-reading on and off (`PageViewModel`'s concert mode).
- `PolkaPieceResume.swift`: `PolkaPieceResume`, the resume point of a visit as music-core keeps it, the one owner of
  which point the visit keeps and of when: `read` (`resume`), `now`, `follow` (from the opening on: as the sound stops, soon after the
  place, the cursor, the speed, the hand or the repeat changed, `ResumePlace.settled`, and while the notes sound every
  `ResumePlace.whileSounding`: `Workspace/KeepingSoon.swift`, `KeepingSoon`, the one rule of when, a recording's place too),
  `keepLast` (asked by `PieceFileKeeper.settled`, so another piece opened while this sounds loses nothing), its own `keep` (`resume.save`, `at` the cursor; one call after another, `allKept`), `leave`; `PolkaPieceAsLeft` holds it as `point`,
  and tells what to keep as the piece is left (`leaving`: nothing while it still opens).
- `PolkaPieceLife.swift`: the sound loaded and the resume point read as the screen opens, and followed from there
  (`leavingNow`, what is kept); kept and written as the app is no longer the active one and as the screen goes (every other change of
  the piece is written as it is made, `PieceFileKeeper`, [platform](platform.md)), the file then told to the
  root, which has the library's card of it read again (`PolkaLibraryFacts.want`);
  `coverNotes`, as a recording of the piece opens over the notes and as they show again: the notes' sound stops,
  and `ScoreController.cover` is written, there alone; under the piece's PDF their sound goes on.
- `PolkaPieceScreen.swift`: the notes' screen on the frame, and over it, as a sibling frame, the recording's screen
  ([polka-recording](polka-recording.md)) of the recording chosen among the materials, or of the one just added
  from outside (`landing`, [polka-intake](polka-intake.md): the materials are read again and it is shown, once): the notes stay alive under it
  (their web view is made once, in its place), with nothing else of their screen built (the frame's `covered`: no
  top bar, strip, shelf, panel or element over the notes, so VoiceOver and the UI tests, which read hidden elements
  too, find none), taking no touch, their sound stopped and their page covered
  (`PolkaPieceSession.coverNotes`, from `materials.on` alone: a covered page takes no key and turns nothing,
  `ScoreController.covered`); the library's notice is told by the screen on top only; and the notes chosen only take the
  recording's screen away. The notes: the web view in `content`,
  `PolkaPieceStrip`, `PolkaPieceShelf`; the page told the view for the shape and concert mode; in sight-reading
  only the notes (`bare`). Its dialogs («Что делает касание», «Свой темп»: `Dialog`) are the frame's `over`, so a
  dialog with a field moves into the room the keyboard leaves and the notes keep their shape.
- `PolkaPieceHeader.swift` (`PolkaPieceHeader`, the shared top bar as the notes fill it, PS-01 and Andrei's answer 7 of
  21.12: the way back, the title and «Ещё»; the notes are the main source, so no source is named here; the pencil's
  button, always there, which turns the lens on: `PolkaPencilCapsule.swift`, the capsule «Карандаш» in the title's room
  (the top bar's `middle`; the word gives way first in a narrow window) with the phrase-boundary tool and the fingers' tool (B-93), Undo and
  «Готово», B-17; `PolkaPencil.swift`: `PolkaPencilTool` and `PolkaPencil`, which of the two tools has the notes, one at a
  time (`take`, `tool(boundary:taking:)`; no state of its own: `PhraseSignsModel.tool` through `PolkaPiecePhrases.setPencil`,
  `FingeringModel.taking` through `ScoreFingering.take`); `putAway`, by the window «Падающие ноты», sight-reading and a cover; `undo` and `canUndo`, the capsule's «Отменить» by tool),
  `PolkaPiecePanels.swift` (the open `Panel` as its view; the screen owns which panel is open and its height),
  `PolkaPieceMore.swift` («Ещё», B-102, in the shared `PolkaMoreGroups`: `PolkaPieceMorePiece`, «Эта
  пьеса», a PDF's too, with a recording beside the notes «Запись пьесы» and «Материалы», which shows the shared `PolkaMaterialsList` in
  the groups' place, «Записи себя» (the screen's `Panel.takes`) and «Сведения о пьесе»; `reading`, «Как читать»: how the pages go, «Размер» for the screen's shape
  (`PageViewSettings.sizes(landscape:)`, shown while the pages turn and are the A4 ones), «Полстраницы вперёд» (shown
  where a half page comes, `PageViewSettings.Shown.aheadComes`), the
  bars, the notes' size, «Игра с листа», «Что делает касание», «Настройки»; one grid, so the choices share a column, a
  rule over every row, in the shared `PolkaMoreButton`), `PolkaTouchGuide.swift` (B-70, brief 4.2.15: the
  dialog over the screen, the shared `PolkaDialog`, listing `PolkaTouch`, the touches that act in this stage,
  each with B-70's sign (`PolkaSign`) and its words, the name over them in a narrow window (E-pupitr-rest-4); Space plays and stops, `ScoreController.playPressed`; a later stage adds its cases, and the stylus' modes theirs),
  `PolkaPieceNotes.swift` (the web view and its VoiceOver elements: the notes with the gestures' actions and the pages
  in view as their value, the bars in
  view, with the pencil's tool on the boundaries and, while the piece is unmarked after the last one
  (`PiecePhrases.unmarked`), «Поставить границу фразы в конце пьесы» at the last barline, the place's edges over their handles and «Курсор звука» over its line, `PolkaSoundCursorElement`, the one that
  observes the player and the line's place (the page's report, `ScoreController.drawnPlaces`, and the notes' scroll while
  VoiceOver runs), its value the bar, adjustable a bar at a time), `PolkaSpokenBars.swift` (`PolkaSpokenBars`, the one
  owner of the bars in view VoiceOver has, which the phrases' numbers and the boundaries stand on: read from the page's
  `frames` once for each `DrawnPlaces.layouts`, moved with the scroll and the zoom without asking it, nothing while
  VoiceOver is off, #1227),
  `PolkaStylusMargin.swift` (over the notes: «назад», «вперёд» and the eraser's sign on the margin; the rules are `Workspace/StylusMargin`),
  `PolkaPieceOverNotes.swift` (`PolkaPieceLine`, the one strip of paper on the
  strip's line close over the shelf (E-notice-2), laid by `PolkaPieceFoot` and a PDF's screen: what the session tells
  (`PolkaPieceTells`, the notice itself), else what lasts, `lasting`: the zoom's, «Звук загружается» (B-14), the trace's, else the observation;
  `PolkaOnLine`, its place there, before the place's popover while it is open; `PolkaPieceOverNotes`, the two halves' plates at the seam), `PolkaPieceReading.swift` (the
  pages in view in words, `pagesInView`, for the open strip and the notes' VoiceOver value; sight-reading's counter is
  `sightReadingPages`, D-01's «страница N из M», both from `pagesWords(page:)`; `returnToPlay`), `PolkaSightReading.swift` (B-27, PD-14: `PolkaNotesSightReading` and `PolkaPdfSightReading` over the one cover that turns
  by a tap or a swipe; the kit's exit slider at the top's middle, slid to its end, leaves, D-01…D-03; VoiceOver's
  escape too; `PolkaSightPages`, the page's words under the notes, which end above them, E-sight-5), `PolkaPieceStrip.swift` (the whole-piece strip, kit «Лист на пюпитре», PS-01…PS-03, in the shared
  `PolkaStrip` ([polka-shared](polka-shared.md)): thin, `strip-rest`, one canvas (`PolkaPieceTrack.swift`, its drawing alone) with the piece's line to its end, or in «Стр.» the pages (`PolkaPagesLine`), the
  own phrases as pencil segments with their numbers (`PolkaPieceSession.ownPhrases`), the place as an `edge` line, the
  stretch in view and the one red cursor; open, `strip`, the same x with the phrases as cells, and over them the line
  (the place's bars, the cursor's bar), the pages in view with the turn buttons while the pages turn, and «Вернуться к
  курсору · такт N» while the cursor is out of sight; a touch or a drag of the open track scrolls the notes
  (`jump(to:)`, to a phrase's start inside one), lights the phrase under the finger and moves neither the cursor nor
  the place; the parts as pencil divisions in a cell, the cursor's cell outlined, after the last boundary the plain line alone (the unmarked rest: no number, no words); at its left
  the one action (`PolkaStripAction`) of `PolkaStripOffer`: «С начала пьесы» as the piece opened, with the line «Как вы
  оставили · … · курсор 17.2»; «Выбрать фразу N» or «Выбрать строку N–M» for «Место не выбрано»;
  of `PolkaPhraseCue` «Выбрать фразу N» after a jump or at the cursor, «Выбрать часть 3б», «Разделить
  здесь» with what the two parts become and the dashed line on the notes (`PhraseSignsModel.showSplit`);
  how far the open strip covers the notes goes to the page (`stripFoot`), which keeps the cursor's line above it;
  VoiceOver «Карта пьесы и фраз», its value the bars on screen, the place, what sounds, the cursor's bar and the pages,
  a screen a step; the stretch in view is read as the pages move and once
  they are drawn, `ScoreController.$shown`), `PolkaStripDoubts.swift` (PD-18: rings and dashed marks on it, from `ScoreDoubts`), `PolkaStripWords.swift` (its words from the bars alone, pure:
  `PolkaStripWords`: the open strip's `line` in numerals, «10–13 · курсор 9.1 из 106», VoiceOver's value `spoken(pages:)` in words, the cursor before, inside or after what sounds), `PolkaPlaceWords.swift` (what the screen writes and VoiceOver says of a place by its bars, `session.placeWords`: `bars`, `spoken`, `chosen` and `cleared` for VoiceOver alone, and the notices of an edge moved and a bar added, each with both; pure), `PolkaPieceShelf.swift` (kit «Полка „Место в центре“», PS-01…PS-08, P-01:
  the light shelf in the kit's `PolkaShelfRows`: the sound, «Повтор» and the hands; the metronome, `PolkaShelfMetronome.swift`, on and off by
  one touch, its settings by «^»; the place between its arrows; the way back (`PolkaPieceShelfBack`); the speed; the side; `leadBar`, the bar
  «+1 перед местом» sounds from), `PolkaPieceShelfMiddle.swift` (`PolkaPieceShelfMiddle`, the only view here that follows the cursor: the
  place, named by the own phrase or part it is over its bars («Часть 3б», «Фраза 2» / «5–8»), a named one by its name, any other
  place by its bars alone (`PlaceName`, `Workspace/PhrasePlace.swift`, the one rule, through
  `PolkaPiecePhrases.words(of:titled:)`), with «^» to the place's panel, a popover over it in landscape, not modal; with no
  place what `PolkaPlaceAtCursor` found, dashed; the arrows by `PolkaPieceLeafing` or `PolkaPhraseArrows`; one width for the whole piece,
  `PolkaPlaceBlock.hasLongName`; «+1 · с 21.» in place of the bars while «+1 перед местом» sounds a bar; `PolkaPieceLabelPicker` over
  the place; `PolkaPieceShelfBack`, what stands right of the second arrow: the hidden notes' hints), `PolkaPieceHands.swift` (issue #1200: left, both, right in one plate, one
  touch each, `sounding`: both where the notes do not tell the hands apart),
  `PolkaPlacePanel.swift` (PS-04: the place's panel, rows of 64: «+1 перед местом» as a switch with its footnote in an (i)
  or why it cannot act in its second line, «+1 после места» with what the place becomes and the button «До 5.»;
  «Назвать» only when the caller
  gives it (`name`, for an own phrase or part: the screen's `Dialog.name`, the kit's `PolkaNameDialog`), «Отсчёт» (`PolkaCountIn.swift`: the one switch as this row and as the card of the metronome's and the takes' panels, dimmed with the reason where the piece's bars are not known), «Метка приёма» with the place's labels and «Поставить» (`label`), «Снять место»; `popoverReach`, how far its popover
  reaches from the shelf's middle, for the notices beside it),
  `PolkaPhrasesPanel.swift` («Фразы», F-04, F-06, F-12, `Panel.phrases`, opened by the strip's last action:
  `PolkaPhraseMap`, the pure rules: `rows`, every phrase then its parts, never the unmarked rest; `marked` and `pair`,
  the two rows marked; `PolkaPhrasesPanel`, the rows in a lazy stack: number by hand, name, bars, the start in notes
  (`PolkaExcerptStart`, a picture made once, [polka-shared](polka-shared.md); rows keyed by the place's number), a touch brings the notes there (`showInNotes`), «Выбрать»
  (`choose`) and «Назвать» (the screen's `Dialog.name`, the panel stays), part rows behind a `line` stripe, with no
  phrases «Своих фраз нет» and the pencil; `PolkaPhrasesFooter`, «Две фразы рядом», then «Показать рядом 2 и 5» and
  «Отмена»; `PolkaPhrasesPanelHost`, the kit's panel with «9 фраз · такты 1–39»),
  `PolkaPieceCompare.swift` (F-07: the two marked places in the shared `PolkaPlacesCompare` over the notes' place,
  the screen's `PolkaPlacesBeside`; `header`, the top bar with the ×, the one way back, and the plate «Фразы 2 и 5 рядом»;
  Play of a place is `PolkaPiecePhrases.listen`: it becomes the place and plays),
  `PolkaWholePiece.swift` («Вся пьеса», B-07, B-16, P-06; `PolkaPlacesBeside.Shown.whole`, shown by the open strip's «Вся
  пьеса» through `showWhole`: the view over the notes' place, `header`, a touch of a bar and of the margin
  (`PolkaPieceTools.paperTouched`), the sound's line, which alone follows the player, and the bars for VoiceOver),
  `PolkaWholePicture.swift` (`PolkaWholePicture`, the one owner of the picture: the lines of the notes on
  the screen in three columns or two (`Sheet`; #1353), drawn once by the score's page, `wholePicture`, without the notes
  `ClosedNotes` hides; beside a panel it is shown smaller as a whole, `PolkaWholePiece.fit`), `PolkaWholeBars.swift` (pure: where a stretch, the sound and a touch lie in it) and
  `PolkaWholeMarks.swift` (`PolkaWholeMarks`, what the musician has in the piece, pure; its drawing over the picture and what the marks mean); tests `PolkaWholePieceTests.swift`,
  `PolkaPieceLabels.swift` (2.0 PR 8, «Метки приёмов»: `PolkaPieceLabelsModel`, a type of its own that the session
  holds as `labels` and serves through `PolkaLabelsHost` (`show`, `told`, `bars`),
  the one owner of the piece's labelled `places`, the `walk` and its `next`, the sign's `menu`: `read` as the piece
  opens, `toggle` (a chip: `put` or `takeOff`), `put` and `restore` (the assistant's, over `kept`), `takeOff` told «Метка снята» with «Вернуть» (`putBack`), every change one `labels.edit` that
  draws the signs again (`LabelSignsModel.show`) and tells the catalogue; `signTapped` chooses the sign's place and
  opens its menu, `menuFollows` closes it when the place changes or the pages move; `arrive(at:)`, the place of a
  label as a new place with the repeat on, `heldWalk`, the walk while the place is its own: then, and on the way to it (`walking`), the session does not
  keep the resume point (`PolkaPieceLife.leavingNow`, in «Ноты крупно» with the musician's own «Повтор», `PolkaPlaceRepeat.ownRepeat`,
  which comes back by `takeRepeat`: the port `PolkaOwnRepeat`);
  `walkOn`; tests `PolkaLabelRulesTests.swift`, and on a wired
  session `PolkaLabelWalkTests.swift`),
  `PolkaPieceLabelElements.swift` (the signs for VoiceOver: a button per labelled place in view over its sign, where the
  page drew it, `LabelSignsModel.spots`; `spoken` places them, laid again as the notes scroll, `actions` are the menu's own
  «Все места «…»» and «Снять метку»; its touch is `signTapped`),
  `PolkaPieceLabelViews.swift` (
  `PolkaPieceLabelPicker`, the popover `PolkaLabelPicker` of the chosen place, from the place's panel, with what is told of the labels (`PolkaSessionNotice.ofLabels`) over its title; `PolkaPieceLabelMenu`, the sign's menu
  beside it, `origin`: «Все места «…»», «Ещё метка этому месту», «Снять метку с этого места»),
  `PolkaPieceLabelCompare.swift` (T-05: two places of a label in the shared `PolkaPlacesCompare`, the screen's `PolkaPlacesBeside`;
  the other piece's bars through `LabelNotes`; `header` with the ×, «К списку» being the piece's line's),
  `PolkaPencilHint.swift` (B-01, kit of 22.12: «фразы ставят карандашом» with an arrow to the pencil and its ×, at most
  once for a piece with no phrases, `ViewStates.pencilHintSeen`, and never again in any piece after its × or the
  musician's first own boundary, the device's `ViewStates.pencilHintOver`: `shows`, `PolkaPiecePhrases.offerPencilHint`,
  `endPencilHint` (the ×, a boundary set, a piece opened with phrases) and `pencilHint`, which
  `PolkaPencilHintOverNotes` observes; `setPencil(true)` puts it away
  for the piece only),
  `PolkaHiddenNotes.swift` (2.0 stage 3, brief 4.9.1–4.9.5, canvas B-09, O-04: «Спрятать ноты» over the kept
  `ClosedNotes`, the one owner of what is hidden: `hide`, `setHands`, the hints `offered` of those `TryFirst` knows,
  read from `understand` and kept taken per place by `TryFirstMemory`, `take`, `show` (the path memory's step
  `tryFirst`), `hideAgain`, `toggleDiffers`; it ends with any other change of the place, sight-reading and a covered
  screen, `end`, said by the top bar's `plate` for the kit's notice time and to VoiceOver; only the shelf's arrow
  takes it along, `carries`, set by `PolkaPhraseArrows.choosing`), `PolkaHiddenShelf.swift` (what stands in the way back's
  place while hidden: `PolkaHiddenHintsButton`, «Подсказки», with its popover `PolkaHiddenHints`, the hidden hand and the rhythm in sound over the
  hints; after a try «Спрятать снова» is in the top bar; `PolkaBrassButtonStyle` of «Показать ноты»; what VoiceOver says of the hiding on a bar, «Ноты спрятаны» and «сыграл иначе», `PolkaHidingBar`),
  `PolkaPieceShelfTools.swift` (`PolkaPieceShelfTools`, the shelf's side: the quiet icons «Падающие ноты», «Инструменты» and
  «Спросить», or «Показать ноты» while hidden; `pressFalling`), `PolkaReadingPanel.swift` (IN-29 «Помощь в чтении»: its sections in the row under the header, `PolkaReadingTabs`;
  `PolkaReadingNames`, «Подписи опорных нот» and «Как отличить», B-22; `PolkaReadingSigns`, B-107; `PolkaAppMark`),
  `PolkaNoPlaceLine.swift` (rule 19: «Место не выбрано», with «Выбрать фразу N» only while the cursor stands in an own phrase, `PolkaPlaceAtCursor`, kit rules 108, the first
  line of every panel whose rows are the place's, tools, rhythm, reading, signs, chords, takes, fingers; `waits`, the
  one reason a row of the place gives while there is none, the shelf's and the place's panel's too),
  `PolkaReadingFingers.swift` (IN-29, IN-30 «Пальцы»: «Показывать подсказку», the ways, «Сделать моими» with what it
  changes and then «Вернуть», one digit touched in the notes, «Как подобрано»), `PolkaFingersRow.swift` (B-93: the pencil's tool
  «пальцы» as the row in the strip's place, `PolkaPieceFoot`; `PolkaFingerDigits`, 1–5 and «Убрать цифру», in the row and in «Пальцы»; `PolkaFingerNote`, VoiceOver's «Нота»; the models: [workspace-fingering](workspace-fingering.md)),
  `PolkaToolsPanel.swift` (B-06: the rows built so far, «Ритм», the metronome's, «Спрятать ноты», «Записать себя», «Аккорды по кругу» and «Помощь в чтении»; `open` opens another panel in its place; the session's `placeWords`, `panelPlace` and `placeName`, how the shelf and a panel name the place, «Фраза 2» for an own
  phrase, «10–13» for any other), `PolkaPieceTools.swift` (stage 3's tools of the open piece, the session's `tools`: it makes `rhythm`, `window`, `repeats`,
  `findings`, `hiding`, `takes`, `chords`, `trace`, `assistant` and `answersSound`, wires them to the piece, the player and each other (`wire`: a take stops as the notes play,
  hidden notes end as the lanes come, the chords leave the notes while they are hidden) and ends the hiding, a take
  and the trace's showing when another view covers the notes
  (`endForCover`, which closes the window too); the session holds no tool's state), `PolkaTakes.swift` (brief 4.9.6, O-03: the takes of the chosen place and of the stretches that lie whole inside it (`TakesStore.takes(of:within:)`), in two groups, `groups(of:at:)`, a take inside captioned by `stretch(of:phrases:beats:)`: the
  record button over `TakeRun` ([playback](playback.md); «Отсчёт», then the microphone), kept by `TakesStore` on this iPad only, heard with a `RecordingPlayer` a take,
  a take begun while the metronome clicks keeps its `TakeClick` and, with `hearClick` on, sounds it again (`TakeClicks`),
  `play`, `playNewAndPrevious`, `compare` (the take, then the place's notes), `remove`, `leave`; `when`, a row's
  «Сегодня, 00:41»; one sound at a time with the notes' player) and `PolkaTakesPanel.swift` (its panel: under «Новая запись» the record
  card, «Записать фразу 2» or with the metronome on «Сыграйте место под метроном» and its tempo, «Отсчёт», the rows with their waves, «Ещё о записи», the lock that shows where the takes are kept; while the panels are away `PolkaTakeSign.swift` shows the time, `PolkaTakeTime`, and stops the take; `newAndPrevious(of:at:)`
  pairs only takes of the place's own start and end, E-rule19-1),
  `PolkaRhythmModel.swift` (stage 3 PR 2; brief 4.4.9 to 4.4.14, 4.6.9: the one owner of what the musician chose of
  the place's rhythm, `PolkaPieceTools.rhythm`: `alone` reads `PlayerSound.rhythm`, `counting`; `soundAlone`, `count`; a place
  taken away turns both off; `rhythm.count` is read off the main thread; `PolkaCountAsk`, what a count was asked for, so a late
  answer is not drawn over another place, E-large-3),
  `PolkaFallingWindow.swift` (the window «Падающие ноты», IN-05 to IN-11, `PolkaPieceTools.window`: the one owner of whether it is `open`
  and of which `View` it shows, the notes falling, the two hands' rhythm or «Ноты крупно»; `present(back:)`, `show`, `close` by the
  musician, back to what it was opened from, `leave` for the notes to show something; `repeats`, `hidesPages`, `showsLanes`; `behind`, the
  picture of the notes under it; with no place it shows the piece from the sound's line and, large, what `PolkaPlaceAtCursor` finds, given to
  `FocusModel.lift`; `PolkaLargeWords`, the card's words. Tests: `PolkaFallingWindowTests`),
  `PolkaHandsRhythm.swift` (which stretch the two hands' rhythm is of, the place or 32 bars from the sound's line, and its reading,
  `rhythm.hands`, for `RollRhythmStrip`),
  `PolkaPlaceRepeat.swift` (`PolkaPieceTools.repeats`, `PolkaOwnRepeat`: «Повтор» held on while the window shows a place, the musician's own
  put back after; `PolkaHeldRepeat`, the rule),
  `PolkaLanesModel.swift` (brief 4.4.9: the owner of the falling notes' page, `RollController` ([roll](roll.md)), made
  with the session and loaded by `prepare()` once the piece is open, so the window never waits for a web view: it tells
  the page the stretch that sounds, or the whole piece `once`, the player's position with its time
  and the key shown, and gives the player what is led, tapped (`seekInLoop`; `.place` in the whole piece) and pressed;
  `sounding`, VoiceOver's words of the sound's position),
  `PolkaRhythmFindings.swift` (brief 4.6.9, B-45: the one owner of how the place's rhythm is made,
  `PolkaPieceTools.findings`: `facts`, music-core's `rhythm.place` read off the main thread by `read`, and `hearing`;
  `showInNotes` and `hear`, a finding's whole bars, `wholeBars`, once as their rhythm alone through its `alone`),
  `PolkaHeardAlone.swift` (the one owner of bars heard once in place of the piece by a Play beside words about them,
  `Player.hearAlone`: which one sounds, its passes one after another, the place's loop and the cursor put back; the rhythm's findings and
  the assistant's answers each have one),
  `PolkaPieceAssistant.swift` (brief 4.14: the assistant with the piece's own words and notes, no state: `about`, `send`,
  `show` rings an answer's bars, `hear` sounds them or both variants of a comparison, `delete` with «Вернуть»; the models
  are `Assistant/`, [assistant](assistant.md); `PolkaAssistantLinks`, the consent and the account page from the root),
  `PolkaAssistantPanel.swift` (canvas B-24: the panel, one of its four contents: the conversation, their list, a gate, the
  consent), `PolkaAssistantFoot.swift` (the field with dictation and «Отправить»), `PolkaAssistantChats.swift` (B-132: the
  list), `PolkaAssistantConversation.swift` (the questions and answers, the one on its way growing in its place, shown
  from its start), `PolkaAssistantCards.swift` (the question, the waiting, a state with what to do), `PolkaAssistantObservationCard.swift`
  (B-24h, «Записать в мои наблюдения?» under an answer, over `AssistantObservationCards`), `PolkaAssistantAnswer.swift` (the
  answer's parts, their sources and actions), `PolkaAnswerText.swift` (a paragraph with its links, the table, the source
  mark), `PolkaAnswerWords.swift` (pure: what a touch of a link does, how VoiceOver hears a paragraph),
  `PolkaAssistantActs.swift` (0045 section 5, B-24e: the one owner of what a question's words had the app do and whether it
  can go back, `PolkaPieceTools.acts`: `all`, each action of music-core's catalogue by its tool's name; `act`, `told`,
  `takeBack`, `backs`), `PolkaAct.swift` (`PolkaAct`, an action: the parts it `changes` and `perform`, the call its button
  makes; `PolkaAskedPlace`), `PolkaPlaceActs.swift`, `PolkaSoundActs.swift`, `PolkaMarkActs.swift` (the actions; a new one is a type and its
  line in `all`), `PolkaActState.swift` (no state: how the parts stand, `closed`, and `putBack`, each by its own Undo),
  `PolkaActChanges.swift` (pure: how the parts stood before and after, and what may go back), `PolkaActWords.swift` (pure:
  the app's line and why something could not be done), `PolkaAssistantDone.swift` (the line with «Вернуть как было»),
  `PolkaPlacesBeside.swift` (what stands over the notes, two places side by side or the whole piece, the screen's `beside`, which the actions set too),
  `PolkaInsteadOfNotes.swift` (its views and their top bars);
  tests `PolkaAssistantActsTests.swift`, `PolkaActWordsTests.swift`,
  `PolkaFallingViews.swift` (IN-05 to IN-11: `PolkaFallingReader` draws the screen by what the window shows; `PolkaFallingBar`, its bar in the
  usual one's place: the three views, the place or «место не выбрано» and the ×; `PolkaFallingContent`, the size over the
  large notes, or the usual sheet with the lanes under it; the notes stay the same view),
  `PolkaLanes.swift` (IN-05 to IN-10: `PolkaLanes`, the row with the hands' colours in words and
  the scale, both away with the panels: `PolkaLanesZoom`, «− ↕ +», «− ↔ +» and «Авто» (`PolkaZoom.swift`), the bars in a row for the hands' rhythm, over the falling notes or the hands' strip;
  a load that failed with «Показать ещё раз»; the line of the sound as VoiceOver's adjustable element, the keyboard as one that moves the keys an octave, E-fall-9),
  `PolkaRhythmPanel.swift` (B-41, B-43: «Ритм» under «Услышать», «Считать», «Разобрать»; the last only
  where `rhythm.place` has a finding; its headings are `PolkaPanelHeading`, [polka-shared](polka-shared.md)), `PolkaRhythmFacts.swift` (B-45: «Ритм места», the repeated figures and the syncopations, each a row that
  shows it in the notes and a round Play that sounds its bars as their rhythm alone; nothing where there is nothing
  to say),
  `PolkaChordRound.swift` (brief 4.4.15, B-49: «Аккорды по кругу», the one owner of whether the round is on, of the bars
  of what sounds with the chord each sounds, `playback.chords` read off the main thread as `Player.selection` changes,
  and of the bar that sounds now, published only as it changes; `set` tells the player, `PlayerSound.chords`; `marks`,
  what the page shows over the bars, none while the notes are hidden, `hideMarks`; the round stays on as the place
  changes and ends with the place or where no chord sounds; `spoken`, a bar's chord in words) and
  `PolkaChordsPanel.swift` (its panel: the switch, «Что звучит» now and next, the bars' grid `PolkaChordCell`, «Где
  сопровождение молчит» `silentWords`), the shelf's `PolkaPieceShelfMiddle` («звучат аккорды» or «звучит
  только ритм» in `PolkaPlaceBlock.state` while the round or the rhythm alone is on),
  `PolkaWorkTrace.swift` (brief 4.3.16, 4.3.17, 7.34, B-106: the trace of the musician's work, from what is already
  kept: `WorkTrace.places` joins the piece's path memory, `path`, and the takes of `TakesStore` into `WorkTracePlace`s,
  `lines` says what was done and when last with no count, `place(at:)` the stretch a touch means; the model
  `PolkaWorkTrace` owns the stretches read, whether the trace shows, asked in «Ещё», and the card open, `touched`,
  `choose`; it keeps the path's step «listen» as `HeardWhole` tells a place's notes sounded whole, once a place a visit)
  and `PolkaWorkTraceViews.swift` (the card `PolkaWorkTraceCard` «Здесь вы
  работали», which names a stretch that is an own phrase or part as `PlaceName` does, `WorkTrace.name`, `spokenName`, and `PolkaToolsBar`, what VoiceOver's bar says of its chord and of the work done there),
  `PolkaMetronomePanel.swift` (B-44: `PolkaMetronomeTempoRow` under the header, the tempo
  in the meter's beats a minute with the switch; «Отсчёт», «Что щёлкает» as six choice rows with a picture of each one's bar, «Щелчок с
  перерывами» with its two counts and the bars in turn; the choice is `Metronome.pattern`, the pictures are music-core's
  `metronome.clicks` answers, read off the main thread after the panel's first frame),
  `PolkaPieceSpeed.swift` (the notes' `extra` of the shared `PolkaSpeedControl`, B-65: the ramp
  «Ускорять по кругу» with its four numbers, `PolkaRampNumbers.swift`, in a row while they fit, E-ramp-10, and the lap and the next step in its line, `rampLine`; the piece's tempo on one line in the note the meter counts, `pieceLine` with
  `TempoReading.countedText`, «Темп пьесы: ♪ = 144 · в нотах ♩ = 72», and «Изменить»), `PolkaTempoDialog.swift` (the dialog with one number field, the docked keyboard on its digits when touched, for «Свой темп» in the meter's beat, its percent or the bound it passed beside it, `OwnTempo`, and for «Темп пьесы» in the note its own is written in, `TempoReading.printed`),
  `PolkaPieceBarFrame.swift` (the bars and their systems from the page's `frames`, for VoiceOver and the line at the
  cursor), `PolkaOpenPanel.swift` (`PolkaOpenPanel`: the panel `kept`, whether it is `behind` the notes, the one `shown`;
  `press` for the shelf's buttons, `leave` for a window's way back, E-polka-panel-8).
- The accessibility ids the walk and the speed tests find: `ml-notes` (the notes), `ml-shelf`, `ml-place` (the place chosen) or `ml-place-offer` (the phrase or line at the cursor),
  `ml-place-panel`, `ml-tools` (the shelf's «Инструменты»), `ml-tools-panel` with `ml-tools-hide`, `ml-tools-show`, `ml-tools-hide-again`,
  `ml-tools-takes`, `ml-hand-left`, `ml-hand-both`, `ml-hand-right` (the shelf's hands), `ml-metronome` with `ml-metronome-settings` («^»), `ml-falling`, `ml-more-materials`, `ml-more-settings`, `ml-hidden-hands`, `ml-hidden-hints`, `ml-hidden-hints-list`, `ml-hidden-hint-<hint>`, `ml-hidden-show`,
  `ml-hidden-again`, `ml-notes-plate`, `ml-metronome-panel`, `ml-takes-panel`, `ml-takes-record`, `ml-takes-both`, `ml-take`, `ml-takes-problem`, `ml-strip` (the strip's track; its value begins with the stretch in view), `ml-panel`, `ml-page` (the pages in view,
  in the open strip only; the notes' value says them always), the sources' rows `ml-materials-notes`
  and `ml-materials-recording` (in «Ещё» here; in the picker `ml-materials` of the recording's top bar).
- The words: `polkaPiece.*` in `Workspace/Words/Workspace.{en,ru}.json`. The page: `src/ipad/App/Web/score.html`
  and `score.css` (the stage-1 marks in the kit's look, every value a `--polka-*` token, the other marks hidden).

## A piece that is only a PDF

The screen of canvas PS-09, PS-14 and PS-16 (#1132), in this folder because a piece with a PDF and notes shows both
(#1134, below). The pages, their turning and the paper's touch: [`pdf.md`](pdf.md), [`workspace-paging.md`](workspace-paging.md).

- `PolkaPdfSession.swift`: `PolkaPdfSession`, holds and wires `pdf` (`PdfController`), `panels`, `told` and the shared
  `Metronome` for the piece (`appeared`; `disappeared`, which writes the project file, for «По дате открытия»); `turn(forward:)` for the arrows and VoiceOver, `paperTouched`,
  `startSightReading` (`PageViewModel`'s concert mode, as over the notes; E-pdf-34);
  `go(to:)` for a page chosen; the pure rules `next` (the page an arrow brings), `landing` (the pages a chosen one opens), `numbers` («1–2»).
- `PolkaPdfScreen.swift`: `PolkaPdfScreen` in `PolkaPdfFrame` (`PolkaPieceFrame` with `fills`), its top bar with «Ещё», told the
  screen's shape (`PolkaPdfRoom`), the pages with their one element for VoiceOver (`ml-pdf`), given the open panel (beside
  one, or in a narrow window, one page; E-pdf-23, 27), the notice.
- `PolkaPdfMore.swift` (PD-06): «Ещё»; its choices are `PdfViewModel`'s ([`pdf.md`](pdf.md)); «Эта пьеса» is the notes'
  own group, `PolkaPieceMorePiece` (`PolkaPieceMore.swift`).
- `PolkaPdfShelf.swift`: the shelf (`PolkaShelfRows`, `alone`: the places of the notes, what a PDF has not empty), `PolkaPdfTempo`, the metronome's
  tempo in beats a minute. `PolkaPdfStrip.swift`: the line of pages over it. `PolkaPagesLine.swift`: that line, a PDF's or the notes' in
  «Стр.», and a finger led along it (E-pdf-22); `PolkaPagesLineMap.swift`: where pages, ticks and numbers stand on it (E-pdf-13, E-leaf-7).
- `PolkaPdfAllPages.swift` (PD-04, PD-05; E-pdf-24): `PolkaPdfContents`, whether the list of all the pages is open and
  their pictures (`Pdf/PdfPictures.swift`), the session's `contents`; `PolkaPdfGrid`, how they stand; the list, over the pages in `PolkaPdfSheet`.
- `PolkaPdfMetronome.swift` (PD-12, PD-13; E-pdf-29 to 31): `PolkaPdfMetronomePanel`, opened by the shelf's tempo: the tempo,
  tapped too (`Playback/TempoTaps.swift`), the count and the click pattern of `Metronome.shared`.
- `PolkaPdfAway.swift` (PD-03; E-pdf-14, 32): `PolkaPdfAwayScreen`, a piece whose PDF is not on this iPad, shown by the root
  while `LibraryModel.away` is one (`AwayReason.isAway`); «Найти файл» is `AwayPrompt.find`.
- The notes read from it (#1133; PD-15 to PD-17, PD-19; E-pdf-35 to 40). `Workspace/PdfNotesReading.swift`:
  `PdfNotesReading`, the reading of one piece's PDF and the owner of its `step` (`look`, `start`, `stop`; `opened` and
  `left` tell it whether the piece is on the screen, so the notes go into that piece or into its file), and
  `PdfNotesReadings`, the root's: the readings by the piece's file and project, which go on while it is left and stay until the notes
  that came are shown (`landing(of:)`, `landed`). `PolkaPdfNotes.swift`: what the screen is given of it, what swaps the
  piece for the one with notes (`PolkaPdfNotesFollow`), «PDF | Ноты: 3 из 5» (`PolkaPdfNotesSwitch`).
  `PolkaPdfNotesPanel.swift`: «Получить ноты», opened from «Ещё».
- Tests: `PdfViewSettingsTests`, `PdfNotesReadingTests`,
  `PolkaPdfTests`, the walk's `PolkaPdfUITests`, a turn's time in a hundred pages `SpeedUITests.testPdfPageTurn`, `PolkaPdfAllPagesTests`.

## The PDF of a piece with notes

Canvas PS-12 (#1134): «PDF | Ноты» (`PolkaSourceSwitch`) puts the PDF's pages over the notes' screen, as a recording's
screen, so the notes and their place live on under it, silent (`PolkaPieceScreen.cover`, `coverNotes(.pdf)`).

- `PolkaPieceLanding.swift`: `PolkaPieceLanding`, what a piece with notes shows first in place of them (a recording just
  added, or the PDF its notes were just read from), and `PolkaPieceLands`, which reads the piece's materials, shows it and
  tells «Ноты готовы» (`ready`).
- `PolkaPdfBeside.swift`: `PolkaPdfBeside`, the screen's: makes the pages' session (`PolkaPdfSession(over:)`, with the
  notes' `told` and `panels`) and keeps it read; opens each view at the line in view of the other (`opens`, `leaves`; E-pdf-51), else by
  the pure rules `page` (where the PDF opens) and `tick` (where the notes come back; E-pdf-18); what brings the notes back by itself (E-pdf-20; `PolkaAssistantActs.toNotes`,
  `Panel.standsOverPdf`); gives the notes' `ScoreDoubts` the PDF, which opens at the page they ask for (`asked`, E-pdf-42).
- `PolkaPdfSameLine.swift` (#1352): `PolkaPdfSameLine`, the line in view kept at its height through «PDF | Ноты»: `start` (where the
  PDF opens), `bringNotes`, `part` (how both stood as the notes came back, for the PDF to open as it was left), `readAhead` (the
  lines of the page asked for next). The notes' side is `Workspace/ScoreLineStand.swift` (`LineStands`, what is asked of them, and
  `ScoreLines`: the page's `placeAt`, `lineAt`, `standAt`), the PDF's `Pdf/PdfRests.swift`; which bars a printed line has, `Pdf/PdfPrintedLines.swift`; where it is on
  the paper, `Pdf/PdfStaves.swift`. The PDF is read as the notes land (`PolkaPdfSession.appeared`), so the first switch knows it. Tests:
  `PolkaPdfSameLineTests`.
- `PolkaPiecePdfScreen.swift`: the PDF's frame and top bar with the notes' own panel and shelf, which over the pages leaves the places of
  what sounds empty (`PolkaPieceShelf.pages`, `PolkaPdfShelfMiddle`, `PolkaPdfTempo`): a PDF is never played (E-pdf-19). «Метроном» there is a PDF's
  (`PolkaPdfMetronomePanel`). The dialogs are the screen's, over either (`PolkaPieceDialogView`). Tests: `PolkaPdfBesideTests`, `PolkaPdfUITests`.

## The contract others may rely on

- The panels go and come back by `PolkaPieceTools.panels` alone ([polka-shared](polka-shared.md), `PolkaPanelsAway`): a
  touch of the empty paper, which the notes' page tells and in the window «Падающие ноты» the lanes' (`blankTapped` of either), or two places side by side (`PolkaPlacesCompare.paper`), not while a finger writes with a pencil's
  tool (`PolkaPencil.takesPaper`) and only once what lies on top is closed (`PolkaPanelsFollow` names it, BP-01), or
  `hide` («Ещё», the sheet's action of `PolkaSheetElement`, the notes' one element for VoiceOver and Switch Control); Esc and Cmd+. bring them back (`PolkaPieceSession.leaving`, asked by `TurningWebView`).
  `PolkaAwayFoot` is what stands at the foot of the screen meanwhile, over the notes and over a PDF: what is told now
  (`PolkaPieceTells`, BP-08; `PolkaAwayTold` tells a failed take or sound there), `PolkaPaperHint`, the first time's words, and `PolkaTakeSign`, the time and «Стоп» of a take being recorded (BP-05). What is open stays its owner's while they are away; `PolkaPanelsFollow.swift` takes the place's rings and an answer's off with them
  and brings them back when something opens. A screen that must be seen whole calls `bringBack`.
- One layout: a screen of a piece is `PolkaPieceFrame` with its slots filled, never a second copy of the layout.
  `PolkaSessionNotice` is the notice of either screen (`PolkaNoticeWait` posts it to VoiceOver and waits the kit's time, not while its (i) is open, E-pupitr-rest-1).
- The screen draws, the session decides: a later lane adds its shelf items to `PolkaPieceShelf`, its top bar controls
  beside «Ещё» (`PolkaPieceHeader`), its rows to `PolkaPieceMore` and its panel (the screen's `Panel`) without a second
  owner of the place, the sound or the pages.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The session: the notice, the stretch in view, whether the strip is open and why (`strip`, `PolkaStripModel`), whether the sound plays or failed, «Такт до места»
(`leadBar`, never kept: Andrei's answer 4 of 17.12), the zoom shown. `PolkaPieceMaterials`: the piece's recordings and which one is
shown over the notes. The screen: the open panel (`open`, a `PolkaOpenPanel`, kept through a turn; the place's, `Panel.place`, is the shelf's popover, never in the frame; while it is open the place's
edges show their handles, `ScoreController.placeHandles`, the page's `input.placeHandles`) and which dialog shows (`Dialog`); the header: whether «Ещё»
is open. Sight-reading is `PageViewModel`'s concert mode (for the piece open, never kept: brief 4.2.11), the tempo and
the ramp `TempoSetting`'s. The place, the sound's position and the pages stay their models' (`SelectionModel`,
`Player`, `ScoreController.pages`).

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet; the stage-1 draft's journeys `turn` and `half-page` in
`tests/ipad/MotiffLabScreens/ScreensUITests.swift` and `PolkaOpeningUITests.swift` (a piece as it was left) walk it. Speed: `SpeedUITests.swift`. Tests:
`tests/ipad/MotiffLabScreens/PolkaPieceUITests.swift`, `PolkaShelfUITests.swift` (the place still in the middle, the hands always there, the metronome by one touch), `MotiffLabTests/PolkaPieceJoinTests.swift` (the lead bar and the added bar), `PolkaShelfLayoutTests.swift` (where the shelf's groups stand at every width), `PolkaPlaceAtCursorTests.swift` (what is offered at the cursor and when it changes, the arrows, the middle's words), `PolkaShelfTests.swift` (the lead bar in the place, the hands, the handles' rule, the bookmark's words), `PolkaStripWordsTests.swift` (the strip's words),
`PolkaPhraseCueTests.swift` (the phrases' names and offers, the rows of «Фразы», the two marked, the bars that differ, an excerpt's request and page, the pencil's first-open line),
`PolkaHiddenNotesTests.swift` (the plate, the own phrase's name, the hints offered, the shelf's items), `TakesStoreTests.swift` (the takes kept and how a row says when), `PolkaTakeGroupsTests.swift` (a place's own takes, those inside it and their captions),
`PolkaChordRoundTests.swift` (the kept answer, the player's request, now and next, the page's marks, the panel's words), `PolkaWorkTraceTests.swift` (the kept path, the stretches, their lines with no count, the touch, heard whole),
`PolkaPieceCursorTests.swift` (the one cursor, `PolkaCursorReturn`), `PolkaStripOpeningTests.swift` (when the strip is open), `PolkaPieceLeavingTests.swift` (the card of the piece left), `PolkaPanelLayoutTests.swift`, `PlaceSelectionTests.swift`
(`InputRules.Gestures.kit`), `tests/shared/selection-places.test.mjs` and `selection-place-layer.test.mjs` (the `touch` rule).
