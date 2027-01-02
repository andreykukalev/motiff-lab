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
  sheet led by the map (`sheet`, `PolkaPieceSheet`), `turn(toPage:)` for the shelf's arrows, and the player's state the shelf shows (`ready`, `repeating`, `hands`, `handsApart`;
  the shelf does not observe the player's position reports).
- `PolkaPlaceEdge.swift`: `PolkaPlaceEdge.moved`, where an edge of the place goes by whole bars (`moveEdge`).
- `PolkaWayBack.swift` (#1418): `PolkaWayBack` (`session.wayBack`), the one owner of the place left and all that stood with it (`Stood`: place, cursor,
  repeat, hand, speed, «+1 перед местом»): `Way`, the pure rule of where the way leads through a chain of places (`leave`, `leads`); told by the
  session (`left(by:)`, an edge moved too, `chose`, `takeBack` for the palm and the assistant's «Вернуть как было»); `go` (the button; with no place left, to the cursor out of sight, `cursorAway`), then `arrives` and `bring` as the place is back.
  Ends with the screen, never in the file. Its readers: `PolkaPieceShelfBack.swift` (the button and its words; the kit's
  `PolkaShelfBackButton`), the empty frame on the map (`PolkaMapPicture`'s `left`) and the sheet's action for VoiceOver. Tests `PolkaWayBackTests.swift`.
- `PolkaCursorReturn.swift`: `PolkaCursorReturn`, a value `wayBack.cursor` holds: the cursor handed to the next change of the place
  (`bringBack(to:)`, `takeReturning`) and the last tap on the notes (`tapped`, `forgetTap`), which a double
  tap's new place goes back before (`before`, the pure rule `cursorBefore`, `doubleTapAnswer`); whether a touch of the
  sheet moved the cursor (`stands`, `placed`, `moved`).
- `PolkaPalm.swift`: `PolkaPalm`, the cursor beside the stylus: held by a touch (`leads`), and put back with the place the
  palm chose (`cursorStands`, for `PalmTouches`).
- `PolkaPiecePhrases.swift`: `PolkaPiecePhrases`, the musician's phrases on the screen, a type of its own that the
  session holds as `phrases` and serves through `PolkaPhrasesHost` (`playing`, `play`, `show`, `closeNotice`); the one
  owner of the pencil's first-open line (`pencilHint`) and
  the pictures of the phrases' starts (`excerpts`). `place` (the own phrase or part the place is), `leafing`, `words(of:titled:)` (`PlaceName`), `choose`, `showInNotes`, `listen`,
  `partsLost` (the parts' boundaries an edit took with it), `name`, `nameGiven(to:)`, `make` («Сделать фразой»), `remove` and `putPhraseBack`
  («Убрать фразу», «Вернуть»), `editBoundary`, `undoEdit`, each edit told with
  «Отменить» (`wire` takes `PhraseSignsModel.boundaryEdited`), `setPencil`, `offerPencilHint`, `closePencilHint`,
  `endPencilHint`. The phrases, their edits and their Undo stay `SelectionModel`'s through `ScoreController.phraseSigns`.
- `PolkaPieceLeafing.swift`: `PolkaPieceLeafing` (`phrases.leafing`), «Стр. | Фразы» (#1414): what the shelf's arrows step by and the map is divided by
  (`by`, kept for the piece on this iPad, `ViewStates.leafing`; `choosable` with own phrases only), the pages each arrow brings (`next`) and where each page starts
  (`starts`, asked of the page once for a layout); `PolkaPieceLeafToggle.swift`, the switch on the map.
- `PolkaPieceMap.swift`: the notes' map (kit «Карта пьесы», NT-07, NT-08) on the shared `PolkaMap` ([polka-shared](polka-shared.md)): `sections`, `bars`;
  each part observes only what it draws, so under the finger only the frame moves (`PolkaPieceMapFrame`; the cursor, `PolkaPieceMapCursor`).
  Its picture is the shared `PolkaMapPicture` under `PolkaStripDoubts.swift` (PD-18: rings and dashed marks, from `ScoreDoubts`).
- The bookmarks (NT-02…NT-06, #1440): `PolkaPieceBookmarks.swift`: `PolkaPieceBookmarks` (`session.phrases.bookmarks`): the flag (`flip`), «Удалить»
  and «Вернуть», the names asked and given, a row's place taken in work, and what is told; the bookmarks themselves are `kept`, a `ContentsController`
  ([marks](marks.md)), which the shelf, the map and the list observe. `PolkaBookmarkEntry`, a row as the list, VoiceOver and the notices name it; `PolkaPlaceNaming`, a place that is no phrase, asked a name.
  `placeNames` (`PlaceNameSign`, #1433): the named places that are no phrase, by their names in the notes (the page's `bookmarks`, `names`) and for VoiceOver (`PolkaPlaceNameElements.swift`).
  `PolkaNotePanel.swift`: «Заметка» (`Panel.note`, B-67) over `Marks/NoteDesk`, and `PolkaNoteOpens`, which opens and closes the panel with the
  note; `PolkaNoteElements.swift`: the notes in words for VoiceOver. Begun without the stylus (#1136): `PolkaPencil.note`, «Заметка» of the panel, and
  `PolkaNamingContents.swift`, what the card «Имя или заметка» unfolds: the place named or a note over it. Tests: `PolkaNoteEntryTests`.
  `PolkaContentsPanel.swift`: the one list, as «Закладки» (`Panel.bookmarks`) and, with the phrases, the margin notes and the pages under it, as
  «Оглавление» (`Panel.contents`). Tests: `PolkaPieceBookmarksTests`.
- `PolkaPieceSheet.swift`: `PolkaPieceSheet` (the session's `sheet`), the notes led by the map (`lead(to:)`, the page's `showStretch`, asked once at a time) and by the
  strip at their right edge (`scrolling`). What of the piece shows is `ScoreController.drawnPlaces.sheet` (`Platform/SheetInView.swift`), told by the page.
- `PolkaNotesOnly.swift` (NT-10…NT-12, #1445): `PolkaNotesOnly` (`sheet.eye`), the one owner of whether the eye is closed: `press`, `open` (a
  place chosen, a boundary, the trace, an answer's places: E-eye-1), the page's `notesOnly` sent again to a new page; `PolkaEyeButton`, and
  `PolkaEyeOpen`, what stands over the notes only with the eye open. Tests: `PolkaNotesOnlyTests`.
- `PolkaPieceOffers.swift`: `PolkaPieceOffers`, which the session holds as `offers`: the three owners below, made and wired in one place.
- `PolkaPieceObservation.swift`: `PolkaPieceObservation` (`offers.observation`, #1131, B-01, B-02), the one observation at a
  piece's first opening, music-core's `beginning`: `offer` (once for a piece, `ViewStates.observationKey`; where it shows the
  pencil's line waits), `show` (its places ringed, `ScoreController.highlight`), `close`, `marks` (whether the rings are its own:
  PolkaPanelsFollow); `PolkaObservationSwitch`, its switch for every piece, in «Ещё»; `PolkaObservationOnLine`, on the
  map's line (`PolkaPieceLine`), a `PolkaNotice` with `dismiss`.
- `PolkaPieceAsLeft.swift`: `PolkaPieceAsLeft` (`offers.asLeft`), a piece opened as it was left (NT-01), the one
  owner of how far it is back and of the cursor it was left at while it stands there (`left`): `resume` (the place, the repeat, the speed, the hand and the cursor back in silence; a place the notes no
  longer hold is told through `PolkaAsLeftHost`), `leaving`, `ends`.
- `PolkaPlaceAtCursor.swift`: `PolkaPlaceAtCursor` (`phrases.atCursor`), the one owner of what may be taken in work with
  no place chosen (PS-03, PS-07): `found`, the own phrase the cursor stands in, else `line(at:bars:beats:)`, the pure rule
  of the system with the cursor from the page's `frames` (`PolkaPieceBarFrame.all`), read once for each layout. It
  follows the cursor also while the piece sounds and publishes only at a phrase's or a line's edge; at rest while a place
  is chosen. Its readers: the shelf's middle, `PolkaNoPlaceOffer`, «Место не выбрано» of the panels, the arrows.
- `PolkaPhraseArrows.swift`: `PolkaPhraseArrows` (`phrases.arrows`), where the shelf's two arrows lead (`before`, `after`:
  `Leads`), by music-core's `phrases.neighbour`, asked as the place, the phrases or the phrase at the cursor change; `go`
  chooses it, or tells why there is none; `choosing` tells the hidden notes to come along (`PolkaHiddenNotes.carries`).
- `PolkaNoPlaceOffer.swift`: `PolkaNoPlaceOffer` (`offers.noPlace`), what is done of the place the shelf's dashed frame offers (PS-07,
  behaviour 4.4.3): `dashed`, the pure rule of a line's edges on the page (`placeOffer`); `ask` (the shelf's «Повтор» with no place, by
  `offers.noPlace.ask`), after which the frame stands out for a moment, `pointed`; `choose`, the frame's touch.
- `PolkaToolsLine.swift` (IN-32, #1424): `PolkaToolsLine` (`offers.line`), the line or own phrase at the cursor that a tool takes where no place is chosen:
  `need` (a tool opened, told by `PolkaToolsGoOn`), `take` («Спрятать ноты»), following the cursor unless `holds`; whose it is: `SelectionModel.taken` and `chosen`; `row`, its words under a
  panel's header, by the session's `toolPlace` (`PolkaPanelPlace.offered`, dashed), and `detail`, under a tool's name on its card. Tests: `PolkaNotesOnlyTests`.
- `PolkaPiecePlaying.swift`: the shelf's playing: «Повтор» (`PlaybackModel` Цикл; with no place dimmed, its touch `offers.noPlace.ask`), «Такт до места» (what sounds,
  `whatSounds`/`sounding`, the place with the bar before it, handed to the model as its selection; the place unchanged),
  «Добавить такт N» (`growth`, `addBar`, a press at a time, `addingBar`; `tellAdded`: one bar at the place's end, refused
  at the piece's end and at `ScoreSelection.mostBars`, told with «Убрать такт N»), `soundWaits`, the ramp (`TempoSetting`, `Player.startRamp`), and their notices (the ramp's
  steps and its stop).
- `PolkaPieceReading.swift`: the reading: the pinch's zoom (KVO on the web view's `zoomScale`) and «Обычный размер»,
  «Тактов в строке» and «Ровные | Плотные» ([`workspace-lines.md`](workspace-lines.md), engraved again at the place in view), half a page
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
- `PolkaPieceUnderLibrary.swift`: `PolkaPieceUnderLibrary`, the notes' screen out of sight (takes, sound, metronome, the pages' memory), and
  the same of a PDF's session. `PolkaPieceComesBack.swift`: what the screen does as it comes back (whose piece opens again, a place asked for
  from a label), and `PolkaNotesRoom`, the notes' room told to `FirstSheets`.
- `PolkaPieceScreen.swift`: the notes' screen on the frame, and over it, as a sibling frame, the recording's screen
  ([polka-recording](polka-recording.md)) of the recording chosen among the materials, or of the one just added
  from outside (`landing`, [polka-intake](polka-intake.md): the materials are read again and it is shown, once): the notes stay alive under it
  (their web view is made once, in its place), with nothing else of their screen built (the frame's `covered`: no
  top bar, map, shelf, panel or element over the notes, so VoiceOver and the UI tests, which read hidden elements
  too, find none), taking no touch, their sound stopped and their page covered
  (`PolkaPieceSession.coverNotes`, from `materials.on` alone: a covered page takes no key and turns nothing,
  `ScoreController.covered`); the library's notice is told by the screen on top only; and the notes chosen only take the
  recording's screen away. The notes: the web view in `content`,
  `PolkaPieceMap`, `PolkaPieceShelf`; the page told the view for the shape and concert mode; in sight-reading
  only the notes (`bare`). Its dialogs («Что делает касание», «Свой темп»: `Dialog`) are the frame's `over`, so a
  dialog with a field moves into the room the keyboard leaves and the notes keep their shape.
- `PolkaPiecePageView.swift`: the view the page of notes is told for that screen as it stands, and again as the iPad turns;
- `PolkaPieceHeader.swift` (`PolkaPieceHeader`, the shared top bar as the notes fill it, NT-01: the way back, the pair of the
  open source, the title with its composer, «Закладки» (`PolkaBookmarksButton`, [polka-shared](polka-shared.md)), the eye (`PolkaEyeButton`, `ml-eye`) and «Ещё»; the pencil's
  button, there but on a piece opened only to read (`PolkaReadOnlySign`), which turns the lens on: `PolkaPencilHand.swift` lays over the foot, in the frame's `hand`, the panel (`PolkaFootPanel`) and the round sign with its steps and the hint (`PolkaPieceHand`; `PolkaPdfHand` on a PDF; open or not is `Workspace/PencilPanel`'s); `PolkaPencilTools.swift`: what the panel holds, in one row or two, PS-05, P-04, B-71…B-74, «Меню» (ST-13); `PolkaPencil.swift`: `PolkaPencilTool` and `PolkaPencil`, which tool has the notes, one at a
  time (`take`, `tool`; no state of its own: `PhraseSignsModel.tool` through `PolkaPiecePhrases.setPencil`,
  `FingeringModel.taking` through `ScoreFingering.take`, a drawing tool the pen's, `PenHolder.draw(with:)`); `putAway`, by the panel «Падающие ноты», sight-reading and a cover; `undo`, `redo` and `canUndo`, `canRedo` by tool); `PolkaPenSettings.swift`: the drawing tool's colours and thicknesses (`PolkaPenSamples.swift`: how each is drawn)),
  `PolkaPiecePanels.swift` (the open `Panel` as its view; the screen owns which panel is open and its height),
  `PolkaPieceMore.swift` («Ещё», B-102, in the shared `PolkaMoreGroups`: `PolkaPieceMorePiece`, «Эта
  пьеса», a PDF's too, «Материалы пьесы», which opens the shared `PolkaMaterialsPanel`, «Фразы» (`ml-more-phrases`), «Вся пьеса» (`ml-more-whole`), «Записи себя» (the screen's `openTakes`, the card in «Инструменты») and «Сведения о пьесе», on the notes also «Оглавление» (`ml-more-contents`); `reading`, «Как читать»: how the pages go, «Размер» for the screen's shape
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
  `PolkaStylusPalette.swift` (the palette at the stylus' tip; `Workspace/StylusPalette`, `PaletteArc`), `PolkaStylusWords.swift` («Проведите по
  нотам» with × while the fill or «Место» waits), the two over the notes or a PDF's pages by `PolkaStylusOver.swift`, which has what the stylus tells too,
  `PolkaPieceOverNotes.swift` (`PolkaPieceLine`, the one message on the
  map's line close over the shelf (E-notice-2), laid by `PolkaPieceFoot` and a PDF's screen: what the session tells
  (`PolkaPieceTells`, the notice itself), else what lasts, `lasting`: the zoom's, a label's walk (`PolkaLabelWalkLine.swift`), «Звук загружается» (B-14), the trace's, else the observation;
  placed by `PolkaOnLine` ([polka-shared](polka-shared.md)); `PolkaPieceOverNotes`, the two halves' plates at the seam), `PolkaPieceReading.swift` (the
  pages in view in words, `pagesInView`, for the map's and the notes' VoiceOver value; sight-reading's counter is
  `sightReadingPages`, D-01's «страница N из M», both from `pagesWords(page:)`), `PolkaSightReading.swift` (B-27, PD-14: `PolkaNotesSightReading` and `PolkaPdfSightReading` over the one cover that turns
  by a tap or a swipe; the kit's exit slider at the top's middle, slid to its end, leaves, D-01…D-03; VoiceOver's
  escape too; `PolkaSightPages`, the page's words under the notes, which end above them, E-sight-5), `PolkaSightArrival.swift` (1.35, SP-05: the stack read at sight in a row: `PolkaPagesAtSight`, what the
  notes' and the PDF's sessions give; `PolkaSightArrival`, a piece that comes in its turn under clean paper until it stands at its first or last page; `PolkaSightUncovers`, what lay over its pages gone;
  `PolkaSightFoot`, the words at the foot with «дальше»), `PolkaPlaceWords.swift` (what the screen writes and VoiceOver says of a place by its bars, `session.placeWords`: `chosen` and `cleared` for VoiceOver alone, and the notices of an edge moved and a bar added, each with both; pure), `PolkaPieceShelf.swift` (kit «Полка „Место в центре“», PS-01…PS-08, P-01:
  the light shelf in the kit's `PolkaShelfRows`: the sound, «Повтор» and the hands; the metronome, `PolkaShelfMetronome.swift` (its `PolkaShelfPlate` is «Сравнить» on the draft's shelf too), on and off by
  one touch, its settings by «^»; the place between its arrows; the way back (`PolkaPieceShelfBack`); the speed; the side; `leadBar`, the bar
  «+1 перед местом» sounds from), `PolkaPieceShelfMiddle.swift` (`PolkaPieceShelfMiddle`, the only view here that follows the cursor: the
  place, named by the own phrase or part it is over its bars («Часть 3б», «Фраза 2» / «5–8»), a named one by its name, any other
  place by its bars over «такты» (`PlaceName`, `Workspace/PhrasePlace.swift`, the one rule, through
  `PolkaPiecePhrases.words(of:titled:)`), or by the name its bookmark has, with the flag of its bookmark (`PolkaPieceBookmarks.flip`), «^» to the place's panel, a popover over it in landscape, not modal; with no
  place what `PolkaPlaceAtCursor` found, dashed; the arrows by `PolkaPhraseArrows`; «+1 · с 21.» in place of the bars while «+1 перед местом» sounds a bar; `PolkaPieceLabelPicker` over
  the place; `PolkaPieceShelfBack`, what stands right of the second arrow: the way back, else «Подсказка» while the notes are hidden, `offersHints`), `PolkaPieceHands.swift` (issue #1200: left, both, right in one plate, one
  touch each, `sounding`: both where the notes do not tell the hands apart),
  `PolkaPlacePanel.swift` (PS-04: the place's panel, rows of 64: «+1 перед местом» as a switch with its footnote in an (i)
  or why it cannot act in its second line, «+1 после места» with what the place becomes and the button «До 5.»;
  «Назвать» only when the caller
  gives it (`name`, for any place: `PolkaPieceBookmarks.asking`, the screen's `PolkaPieceDialog`, the kit's `PolkaNameDialog`), «Метка приёма» with the place's labels and «Поставить» (`label`), the first row, «Снять место»; «Фраза» is `PolkaPlacePhrase.swift`: `PolkaPlacePhrase`, what the place is to the phrases (free, own, inside, over) and why it cannot be one, and its row; `popoverReach`, how far its popover
  reaches from the shelf's middle, for the notices beside it),
  `PolkaPhrasesPanel.swift` («Фразы», F-04, F-06, F-12, `Panel.phrases`, opened by the strip's last action:
  `PolkaPhraseMap`, the pure rules: `rows`, every phrase then its parts, never the unmarked rest; `marked` and `pair`,
  the two rows marked, `still`, those of them there are yet (they stay with the panel closed); `PolkaPhrasesPanel`, the rows in a lazy stack: number by hand, name, bars, the start in notes
  (`PolkaExcerptStart`, a picture made once, [polka-shared](polka-shared.md); rows keyed by the place's number), a touch brings the notes there (`showInNotes`), «Выбрать»
  (`choose`) and «Назвать» (the screen's `Dialog.name`, the panel stays), part rows behind a `line` stripe, with no
  phrases «Своих фраз нет» and the pencil; `PolkaPhrasesFooter`, «Две фразы рядом», then «Показать рядом 2 и 5» and
  «Отмена»; `PolkaPhrasesPanelHost`, the kit's panel with «9 фраз · такты 1–39»),
  `PolkaPieceCompare.swift` (F-07, F-19…F-24, B-21; #1454: any two places of the piece compared, over the notes' place, the screen's
  `PolkaPlacesBeside`: the line over the notes with «Сыграть отличия» and «Как написано», the page, and under it «К 3. ›» «К 7. ›»; `header`,
  the top bar with the ×, the one way back, and the plate «Фразы 2 и 5»; `PolkaPanelsAction`),
  `PolkaPlaceBeside.swift` (pure: a place that stands so, what it is of the musician's phrases, its bars, the `title` of two),
  `PolkaComparison.swift` (pure: music-core's `places.compare` with the notes to hear it by: `steps(of:)`, what each button plays, `shown`, what the
  page is told), `PolkaComparisonModel.swift` (the one owner of what was read, of «Как написано», of what sounds of the two, by `PolkaHeardAlone`, and of
  the difference heard last), `PolkaCompareSheet.swift` (the page `Web/compare.html` as the app holds it, told again when it loads);
  tests `PolkaComparisonTests.swift`, `ComparePageContractTests.swift`,
  `PolkaSheetPage.swift` (the web view of a sheet of rows, this one's and the draft's: `loaded`, `lost`, `said`, and `PolkaSheetView`, which puts it on the screen),
  `PolkaWholePiece.swift` («Вся пьеса», B-07, B-16, P-06; `PolkaPlacesBeside.Shown.whole`, shown by «Вся
  пьеса» in «Ещё» through `showWhole`: the view over the notes' place, a touch of a bar and of the margin
  (`PolkaPieceTools.paperTouched`), the sound's line, which alone follows the player, and the bars for VoiceOver),
  `PolkaWholePicture.swift` (`PolkaWholePicture`, the one owner of the picture: the lines of the notes on
  the screen in three columns or two (`Sheet`; #1353), drawn once by the score's page, `wholePicture`, without the notes
  `ClosedNotes` hides; beside a panel it is shown smaller as a whole, `PolkaWholePiece.fit`), `PolkaWholeBars.swift` (pure: where a stretch, the sound and a touch lie in it) and
  `PolkaWholeMarks.swift` (`PolkaWholeMarks`, what the musician has in the piece, pure; and what the marks mean), `PolkaWholePen.swift` (their drawing over the picture, `PolkaWholeBracket`, a bracket and a name going round the `numbers` printed, #1361),
  `PolkaWholeHeader.swift` (its top bar, `PolkaWholeFollows`: what goes with it and its panels), `PolkaWholeFoot.swift` (the line over the shelf: the ways to sections, `PolkaSectionWays`, the panel «Разделы» of the marking, `PolkaFootPanel`, with the chosen section and its name, in two rows in a narrow window); it has no strip, its notices stand over
  its foot (`PolkaInsteadOfNotes`); tests `PolkaWholePieceTests.swift`,
  `PolkaPlayNow.swift` (1.38, brief 4.7.6, 4.7.9: `PolkaPlayNow`, held by `PolkaPieceOffers`, the one owner of «Сыграть сразу»: the `place` (the
  musician's, else the line of `PolkaToolsLine`, else their section there), the `part` that sounds, the bass's kind, `together` (the app plays the
  melody) and the chords over the notes, which `PolkaChordRound.watch` shows; `press`, `touched` (a bar of the whole piece), `show`, by
  `PolkaWholeFollows` as the panels go), `PolkaPlayNowPanel.swift` (`PolkaPlayNowPanel`, VP-14,
  B-113; its Play is `PolkaRoundPlay.swift`) and `PolkaByChordsPanel.swift` («Играть по аккордам» at the notes, B-112); tests `PolkaPlayNowTests.swift`,
  `PolkaStructure.swift` (1.38, brief 4.7.1, 4.7.8; VP-01…VP-12, VP-17, O-06: `PolkaStructure`, held by `PolkaPieceOffers`, the one owner of «Как устроена»: `answer` and `guess` as music-core gives them,
  read while the whole piece shows, the `tint` of the new bars or the repeats, what of them sounds (`alone`), `looked`, the bar the sheet goes to), `PolkaOwnReading.swift` (`PolkaOwnReading`,
  the one owner of the musician's own sections, chords and key on the screen and of their Undo; every change is `ownReading.edit`), `PolkaSectionMarking.swift` (`PolkaSectionMarking`: whether the musician marks,
  the section chosen, the edge in hand, the name written; pure rules of an edge between its neighbours), `PolkaStructurePanel.swift` («В нотах», «Новое и повторы»; `PolkaFoldedWords.swift` has the folded line under it and the chip of what is the musician's, `PolkaOwnChip`; `PolkaKeyChoice.swift` the keys to name), `PolkaSectionGuessPanel.swift` («Вариант приложения»),
  `PolkaWholeSections.swift` (over the picture: the tint, both rows of brackets, the flags of the changes, the grips and the magnifier `PolkaWholeLens`); tests `PolkaStructureTests.swift`,
  `PolkaPieceLabels.swift` (2.0 PR 8, «Метки приёмов»: `PolkaPieceLabelsModel`, a type of its own that the session
  holds as `labels` and serves through `PolkaLabelsHost` (`show`, `told`, `bars`),
  the one owner of the piece's labelled `places`, the `walk` and its `next`, the sign's `menu`: `read` as the piece
  opens, `toggle` (a chip: `put` or `takeOff`), `put` and `restore` (the assistant's, over `kept`), `takeOff` told «Метка снята» with «Вернуть» (`putBack`), `askMove` and `move` (a step of the pen's history, or told with «Вернуть»), every change one `labels.edit` that
  draws the signs again (`LabelSignsModel.show`) and tells the catalogue; `signTapped` chooses the sign's place and
  opens its menu, `menuFollows` closes it when the place changes or the pages move; `arrive(at:)`, the place of a
  label as a new place with the repeat on, `heldWalk`, the walk while the place is its own: then, and on the way to it (`walking`), the session does not
  keep the resume point (`PolkaPieceLife.leavingNow`);
  `walkOn`; tests `PolkaLabelRulesTests.swift`, and on a wired
  session `PolkaLabelWalkTests.swift`),
  `PolkaPieceLabelElements.swift` (the signs for VoiceOver: a button per labelled place in view over its sign, where the
  page drew it, `LabelSignsModel.spots`; `spoken` places them, laid again as the notes scroll, `actions` are the menu's own
  «Все места «…»», «Перенести» and «Снять метку»; `PolkaLabelMoveBar`, a bar's action while it asks; its touch is `signTapped`),
  `PolkaPieceLabelViews.swift` (
  `PolkaPieceLabelPicker`, the popover `PolkaLabelPicker` of the chosen place, from the place's panel, with what is told of the labels (`PolkaSessionNotice.ofLabels`) over its title; `PolkaPieceLabelMenu`, the sign's menu
  beside it, `origin`: «Все места «…»», «Ещё метка этому месту», «Перенести», «Снять метку с этого места»),
  `PolkaPieceLabelCompare.swift` (T-05: two places of a label in different pieces, each under its piece's title with Play and «Открыть в пьесе»,
  nothing said of how they are alike; the other piece's bars through `LabelNotes`, its Play opens it with the same two (`PolkaPlacesBeside.listen`,
  `playArrived`); `header` with «‹ К списку»; `PolkaLabelledPlaces`, the view of plain values; two places of one piece are
  `PolkaPieceCompare`'s; tests `PolkaLabelledPlacesTests.swift`),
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
  takes it along, `carries`, set by `PolkaPhraseArrows.choosing`), `PolkaHiddenHints.swift` (`PolkaHiddenHints`,
  opened by «Подсказка» of `PolkaPieceShelfBack` in `PolkaHintsCard`, else in the card of «Спрятать ноты», the rhythm in sound over the
  hints; `PolkaHiddenHands`, which hand is hidden, in that card; what VoiceOver says of the hiding on a bar, «Ноты спрятаны» and «сыграл иначе», `PolkaHidingBar`),
  `PolkaPieceShelfTools.swift` (`PolkaPieceShelfTools`, the shelf's side: the quiet icons «Падающие ноты», «Инструменты» and
  «Спросить», there while the notes are hidden too), `PolkaReadingContents.swift` («Помощь в чтении», IN-28 to IN-31: «Названия | Пальцы | Знаки», the part being
  `PolkaToolCards.help`; `PolkaNamesHelp`, `PolkaSignsHelp` with `PolkaSignRow`), `PolkaPieceNames.swift`
  (`PolkaPieceNames`: «Как называть ноты» changed with the piece open, music-core told and what shows names read again),
  `PolkaNoPlaceLine.swift` (rule 19: «Место не выбрано», with «Выбрать фразу N» or «Выбрать строку 6–12» by `PolkaPlaceAtCursor`, kit rules 108, the first
  line of every panel whose rows are the place's, rhythm, reading, signs, chords, takes, fingers; `waits`, the
  one reason a row of the place gives while there is none, the shelf's and the place's panel's too),
  `PolkaFingersContents.swift` (`PolkaFingersHelp`, «Пальцы», IN-29, IN-30: «Показывать в нотах» with «Выбранное | Вся пьеса», the ways, the 1–5 row once a note is touched), `PolkaFingersRow.swift` (B-93: the pencil's tool
  «пальцы» as the row under the pencil's tools, `PolkaPieceFoot`; `PolkaFingerNote`, VoiceOver's «Нота» (`PolkaFingerNoteWords`), and `PolkaFingerDigits`, 1–5 and «Убрать цифру», in the row
  and in «Пальцы»; the models: [workspace-fingering](workspace-fingering.md)),
  `PolkaToolsPanel.swift` (TL-01, IN-32: «Инструменты» of the notes: how each card stands, `look`, `detail`, `PolkaToolWaits`, what its touch does and what it holds;
  `PolkaToolsLeads`, where the cards lead out; `PolkaToolsPlaceRow`, the row under the header; the session's `placeWords`, `panelPlace` and `placeName`, how the shelf and a panel name the place, «Фраза 2» for an own
  phrase, «10–13» for any other), the cards themselves, one design for the notes and a PDF: `PolkaTool.swift` (`PolkaTool`, a new tool is a case here and its contents in the panel, and
  `PolkaToolOrder`, the one owner of the cards' order, `motiff.tools.order` on this iPad), `PolkaToolCards.swift` (the one owner of which cards are open and which act, a screen's
  `@State`; the tools' models are followed, `follow`, never told), `PolkaToolList.swift` (the list, its drag and where it comes open), `PolkaToolCard.swift` (`PolkaToolLook`, the card, `polkaToolRow`, a row
  inside it, `PolkaToolLink`, `PolkaToolAction`), `PolkaToolArrival.swift` (pure: which card is in view as the panel opens); a card on its way and its grip are `PolkaRowDrag` and `PolkaRowGrip` ([polka-shared](polka-shared.md)); tests `PolkaToolCardsTests`;
  `PolkaPieceTools.swift` (stage 3's tools of the open piece, the session's `tools`: it makes `window`, `repeats`, `rhythm`,
  `hiding`, `takes`, `chords`, `trace`, `assistant`, `answersSound` and `drafts`, wires them to the piece, the player and each other (`wire`: a take stops as the notes play,
  hidden notes end as the lanes come, the chords leave the notes while they are hidden) and ends the hiding, a take
  and the trace's showing when another view covers the notes
  (`endForCover`, which closes the window too); the session holds no tool's state), `PolkaTakes.swift` (it and the `PolkaTake*` files but `PolkaTakesContents` are in `Workspace/`, for a recording's takes are the same; brief 4.9.6; O-03, TL-02; #1423: recording oneself over notes and over a PDF, `wire(piece:score:)`,
  `wire(pdf:page:)`: the one owner of what a take is of (`Spot`: the chosen place, or `open`, the playhead or the page), of the take `made` that the plaque offers, and of what went wrong;
  `toggleRecording`, `togglePause`, `stopOnPlaque`, `again`, `remove`, `leave`; pure, `shown(_:at:)`, `groups(of:at:)`, the place's own takes and those of the stretches inside it, and `newAndPrevious(of:at:)`,
  only of the place's own start and end, E-rule19-1). It drives `TakeRun` ([playback](playback.md)) and holds `PolkaTakeList.swift` (the list and its waves, over `TakesStore`, [platform](platform.md)) and
  `PolkaTakeSound.swift` (takes heard, with the metronome's click of `TakeClick`). `PolkaTakeWords.swift`: «Дубль 3», «сегодня, 0:19», the stretch of a take, `when`. The views:
  `PolkaTakesContents.swift` (the card; `PolkaTakesCard`, its order, a PDF's too), `PolkaTakeRecording.swift` (`PolkaTakeRecordRow`, the switches of `TakeSwitch` or «Пауза»,
  `PolkaTakeTime`), `PolkaTakeRow.swift`, and `PolkaTakePlaque.swift` (`ml-takes-plaque`): the plaque while the card is not in view; `PolkaTakePlaqueReader` tells the frame when it stands),
  `PolkaRhythmModel.swift` (stage 3 PR 2; brief 4.4.9 to 4.4.14, 4.6.9: the one owner of what the musician chose of
  the rhythm, `PolkaPieceTools.rhythm`: `alone` reads `PlayerSound.rhythm`, `counting`, `countAt`, `noMeter`; `soundAlone`, `count`; a place
  taken away turns the rhythm alone off, the count goes back to where it stands with none; `rhythm.count` is read off the main thread; `PolkaCountAsk`, what a count was asked for, so a late
  answer is not drawn over another place, E-large-3), `PolkaWhereShown.swift` (TL-03, «Где показывать»: `PolkaShownWhere`, the one rule of
  where a tool's marks stand, top of the page, place or piece, held by the count, by the names and by the fingers, each its own; the switch under their toggles),
  `PolkaFallingWindow.swift` (the panel «Падающие ноты», IN-05 to IN-10, `PolkaPieceTools.window`: the one owner of whether it is `open`
  and of which `View` it shows, the notes falling at every opening or the two hands' rhythm; `present(back:)`, `show`, `close` by the
  musician, back to what it was opened from, `leave` for the notes to show something; while it is open the player plays a place once with «Повтор» off
  (`PlaybackModel.Event.once`, E-large-9), and with no place the whole piece falls once; `playing`, the hands named over the lanes;
  `seen`, what stands on the screen once its height is known. The shelf's button is `PolkaPieceSession.pressFalling`
  (`PolkaPieceShelfTools.swift`). Tests: `PolkaFallingWindowTests`),
  `PolkaFallHeight.swift` (behavior.md, 4.4.9: the one owner of the panel's height, `PolkaFallingWindow.height`: two lines as the notes' page tells them, `fit`, or the finger's,
  `lead` and `letGo`, or a step; what the frame draws of it, `height(in:)` and `held`; test `PolkaFallHeightTests`) with `PolkaFallHandle.swift` (the line a finger leads, IN-05),
  `PolkaViewCrossing.swift` (behavior.md, part 10; `PolkaViewCrossing.shared`: one view of the piece gives way to another, the PDF, «Вся пьеса», the
  falling notes: `begin` lays a picture of the window over it, `arrive`, once the new view stands, fades it and takes the chosen place to its new one)
  with `PolkaPlaceSeen.swift` (the place's line in view, found in the notes, `PolkaNotesStand`, in a draft's sheet, `PolkaDraftStand`, and in the whole piece; test `PolkaPlaceSeenTests`),
  `PolkaHandsRhythm.swift` (which stretch the two hands' rhythm is of, the place as it sounds or 32 bars round the cursor, read again before the strip comes to their end, and its reading,
  `rhythm.hands`, for `RollRhythmStrip`),
  `PolkaLanesModel.swift` (brief 4.4.9: the owner of the falling notes' page, `RollController` ([roll](roll.md)), made
  with the session and loaded by `prepare()` once the piece is open, so the window never waits for a web view: it tells
  the page the stretch that sounds, or the whole piece, as its `Course` says, the player's position with its time, at the end of a place played once that end,
  the key shown and the one `hand` that plays, and gives the player what is led, tapped (`seekInLoop`; `.place` in the whole piece) and pressed;
  `sounding`, VoiceOver's words of the sound's position),
  `PolkaRhythmFindings.swift` (brief 4.6.9, B-45: the one owner of how the place's rhythm is made,
  `PolkaRhythmModel.findings`: `facts`, music-core's `rhythm.place` read off the main thread by `read`, and `hearing`;
  `showInNotes` and `hear`, a finding's whole bars, `wholeBars`, once as their rhythm alone through its `alone`),
  `PolkaHeardAlone.swift` (the one owner of bars heard once in place of the piece by a Play beside words about them,
  `Player.hearAlone`: which one sounds, its passes one after another, the place's loop and the cursor put back; the rhythm's findings and
  the assistant's answers each have one),
  `PolkaPieceAssistant.swift` (brief 4.14: the assistant with the piece's own words and notes, no state: `about`, `send`,
  `show` rings an answer's bars or goes to a place of the question, `begin` and `mark` («Отметить в нотах»), `answer(ready:)`, `closeReady` and `discuss` for the ready answers and their rings, `hear` sounds bars, both variants of a comparison or places one after another, `delete` with «Вернуть»; the models
  are `Assistant/`, [assistant](assistant.md); `PolkaAssistantLinks`, the consent and the ways to the sign-in and the settings' parts from the root),
  `PolkaAssistantPanel.swift` (canvas B-24, NE-24: one frame in every state: the header, the middle that alone scrolls, the foot in «Разговор»), `PolkaAssistantTop.swift` (the two parts, and
  under them the places or «Новый разговор» with the list's button), `PolkaAssistantAbout.swift` (a chip for each place with «+», or «Вся пьеса», one for both parts),
  `PolkaAssistantAddList.swift` (NT-15: what «+» offers), `PolkaAskedPlaces.swift` (no state: the question's places, and the phrases and
  bookmarks not among them, as the panel names them; `PolkaAttachedPlace`), `PolkaAskedInNotes.swift` (`PolkaPieceTools.askedInNotes`: the place
  chosen in the notes told to the question, its places tinted there while the panel is open; `PolkaAssistantMarking`, the panel put away
  while «Отметить в нотах» waits; tests `PolkaAskedPlacesTests`),
  `PolkaAssistantFoot.swift` (the field, always in the same place, with dictation, «Отправить» or «Остановить»), `PolkaAssistantFootLine.swift` (the one
  line over it, pure `of`: no network or Pro), `PolkaAssistantReady.swift` («Готовые ответы»: the questions, an answer in their place, «Обсудить»), `PolkaAssistantChats.swift` (B-132: the
  list), `PolkaAssistantConversation.swift` (the questions and answers, the one on its way growing in its place, shown
  from its start), `PolkaAssistantSpoken.swift` (what VoiceOver hears of the question on its way, in both parts), `PolkaAssistantCards.swift` (the question, the waiting, a state with what to do), `PolkaAssistantObservationCard.swift`
  (B-24h, «Записать в мои наблюдения?» under an answer, over `AssistantObservationCards`), `PolkaAssistantAnswer.swift` (the
  answer's parts, their sources and actions), `PolkaAnswerPlaces.swift` (a ready answer's rows and places, «Убрать ответ из нот»), `PolkaAnswerText.swift` (a paragraph with its links, the table, the source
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
  tests `PolkaAssistantActsTests.swift`, `PolkaMarkActsTests.swift` (over `PolkaActsTestCase`), `PolkaActWordsTests.swift`,
  `PolkaFallingViews.swift` (IN-05, IN-09: the panel at the notes' foot, `PolkaFrameFoot.falling`; `PolkaFallRoom`, which tells its height the notes' room),
  `PolkaLanes.swift` (IN-05, IN-07, IN-50: `PolkaLanes`, the one row with the two views (`PolkaLanesEnds` where they and the × have a line of their own), the hands' colours with their names,
  the scale and the ×: `PolkaLanesZoom`, «Т» of the notes' names (the choice is the device's setting `roll.noteNames`, `PolkaLanesModel.namesSetting`), «− 2 такта +» and «− 5 октав +», whose number opens the keys' shift by an octave (`PolkaZoom.swift`, `PolkaZoomMenu`), over the falling notes alone (IN-10 has none; `PolkaRhythmBarsElement` is VoiceOver's);
  a load that failed with «Показать ещё раз»; the line of the sound as VoiceOver's adjustable element, the keyboard as one that moves the keys an octave, E-fall-9),
  `PolkaRhythmContents.swift` (B-41, B-43: «Ритм», its card; «Как устроен ритм этого места» only
  where `rhythm.place` has a finding), `PolkaRhythmFacts.swift` (B-45: «Ритм места», the repeated figures and the syncopations, each a row that
  shows it in the notes and a round Play that sounds its bars as their rhythm alone; nothing where there is nothing
  to say),
  `PolkaChordRound.swift` (brief 4.4.15, B-49: «Аккорды по кругу», the one owner of whether the round is on, of the bars
  of what sounds with the chord each sounds, `playback.chords` read off the main thread as `Player.selection` changes,
  and of the bar that sounds now, published only as it changes; `set` tells the player, `PlayerSound.chords`; `marks`,
  what the page shows over the bars, none while the notes are hidden, `hideMarks`; the round stays on as the place
  changes and ends with the place or where no chord sounds; `spoken`, a bar's chord in words) and
  `PolkaChordsContents.swift` (its card: the switch, now and next, the bars' grid `PolkaChordCell`, where the
  accompaniment is silent, `silentWords`; the musician's own chord in their hand), `PolkaCorrectChord.swift` (the way from a place's
  chords to the sheet of one, in that card, in «Гармония и строение» and under the assistant's ready answers), `PolkaHarmony.swift`
  (brief 4.6.6, 4.7.17, B-03, O-05: `PolkaHarmony`, held by `PolkaPieceOffers`, the one owner of what is said of the chosen place, `read`: its keys, the app's
  ready answers `PolkaReadyQuestion`, the places with the notes of a chord the musician said; it reads only while shown, and tells the round and «Сыграть сразу»
  that the musician's reading changed), `PolkaOwnChord.swift` (B-18: `PolkaOwnChord`, the one owner of the bar whose chord is open, its `sheet` and the chord put
  together, `chosen`; `put` and `clear` go through `PolkaOwnReading`; `PolkaChordParts`, a chord's symbol by its parts), `PolkaReferenceHeard.swift` (a chord or a scale of the
  reference heard at the place), their panels `PolkaHarmonyPanel.swift` and `PolkaOwnChordPanel.swift` (`PolkaChordKeys`), tests `PolkaHarmonyTests.swift`; the shelf's `PolkaPieceShelfMiddle` («звучат аккорды» or «звучит
  только ритм», else «ноты спрятаны», in `PolkaPlaceBlock.state`, `state(chords:rhythm:hidden:)`),
  `PolkaWorkTrace.swift` (brief 4.3.16, 4.3.17, 7.34, B-106: the trace of the musician's work, from what is already
  kept: `WorkTrace.places` joins the piece's path memory, `path`, and the takes of `TakesStore` into `WorkTracePlace`s,
  `lines` says what was done and when last with no count, `place(at:)` the stretch a touch means; the model
  `PolkaWorkTrace` owns the stretches read, whether the trace shows, asked in «Ещё», and the card open, `touched`,
  `choose`; it keeps the path's step «listen» as `HeardWhole` tells a place's notes sounded whole, once a place a visit)
  and `PolkaWorkTraceViews.swift` (the card `PolkaWorkTraceCard` «Здесь вы
  работали», which names a stretch that is an own phrase or part as `PlaceName` does, `WorkTrace.name`, `spokenName`, and `PolkaToolsBar`, what VoiceOver's bar says of its chord and of the work done there),
  `PolkaMetronomePanel.swift` (IN-27: the switch under the header, `PolkaMetronomeSwitchRow`, a PDF's too; «Когда щёлкает», `PolkaMetronomeTempo` with
  the music's tempo and the metronome's own; «Щелчок и точки вверху», both `MetronomeChoices`; «Что щёлкает» as six choice rows with a picture of each one's bar, «Щелчок с
  перерывами» with its two counts and the bars in turn; the choice is `Metronome.pattern`, the pictures are music-core's
  `metronome.clicks` answers, read off the main thread after the panel's first frame),
  `PolkaPieceTempo.swift` (NT-01: the notes' tempo on the shelf, «♪ = 101» over «(0.7×)» or «до 144» while the ramp climbs, its − and + by a
  metronome's marks; `PolkaPieceTempoAhead`, its window made once ahead), `PolkaPieceTempoWindow.swift` (IN-22: the number large between −1 and
  +1, the slider, five ready shares, then the next two), `PolkaPieceOwnTempo.swift` («Темп пьесы» with where it comes from and «вернуть 144»;
  `PolkaPieceTempoEdit` tells music-core once the finger rests), `PolkaTempoRamp.swift` (IN-23: «Ускорять по кругу», `line` the round and the next
  tempo, the step and the rounds) and `PolkaTempoLadder.swift` (its columns and the two ends of its rail), `PolkaTempoWords.swift` (the tempo in
  words, shown and said, one way for the shelf, the window, the notices and the assistant's line; `TempoSetting` owns what they show),
  `PolkaPieceBarFrame.swift` (the bars and their systems from the page's `frames`, for VoiceOver and the line at the
  cursor), `PolkaOpenPanel.swift` (`PolkaOpenPanel`: the panel `kept`, whether its window is `behind` the notes, the one `shown`,
  what «Инструменты» brings back, the cards or «Ритм места»; `press` and `shows` for the shelf's buttons, `leave` for a window's way back, E-polka-panel-8, 22; `Panel.stepBack`,
  where its «‹» leads, and `isAboutPlace`, whether a panel is of the place), `PolkaToolsGoOn.swift` (what a tool does goes on at the
  cards and what they open and ends as they are closed, E-polka-panel-24; a take being recorded only as the notes go from view, E-takes-3; `PolkaToolsCardsFollow`, over the main notes and the others alike: the line for the open cards, and a window brought back), `PolkaCarriedScore.swift`
  (the notes on their way to another room, [polka-shared](polka-shared.md) `PolkaFrameMotion`).
- The accessibility ids the walk and the speed tests find: `ml-notes` (the notes), `ml-shelf`, `ml-place` (the place chosen) or `ml-place-offer` (the phrase or line at the cursor),
  `ml-place-panel`, `ml-tools` (the shelf's «Инструменты»), `ml-tools-panel` with `ml-tools-place`, a card's header `ml-tools-<tool>` (`falling`, `hide`, `takes`, `rhythm`, `chords`, `reading`), its grip `ml-tools-grip-<tool>`, and `ml-tools-show`, `ml-hand-left`, `ml-hand-both`, `ml-hand-right` (the shelf's hands), `ml-metronome` with `ml-metronome-settings` («^»), `ml-falling`, `ml-more-materials`, `ml-more-settings`, `ml-hidden-hands`, `ml-hints`, `ml-hidden-hints-list`, `ml-hidden-hint-<hint>`,
  `ml-notes-plate`, `ml-metronome-panel`, `ml-takes-panel`, `ml-takes-record`, `ml-takes-both`, `ml-take`, `ml-takes-problem`, `ml-map` (the map; its value begins with the stretch in view and ends with the pages), `ml-leaf-pages` and `ml-leaf-phrases` («Стр. | Фразы»), `ml-way-back`, `ml-label-walk`, `ml-panel`, `ml-panel-back` («‹» with where it leads), the sources' rows `ml-source-row-pdf`,
  `-recording` and `-notes` (in «Ещё» here; in the list `ml-sources` opens from the top bar).
- The words: `polkaPiece.*` in `Workspace/Words/PolkaPiece.{en,ru}.json`, the assistant's, the pencil's, the tools' and the takes' in
  `PolkaAssistant`, `PolkaPencil`, `PolkaTools` and `PolkaTakes` beside it (which key goes where: `SCREENS` in
  `tests/shared/i18n.test.mjs`). The page: `src/ipad/App/Web/score.html`
  and `score.css` (the stage-1 marks in the kit's look, every value a `--polka-*` token, the other marks hidden).

## A piece that is only a PDF

The screen of canvas PS-09, PS-14 and PS-16 (#1132), in this folder because a piece with a PDF and notes shows both
(#1134, below). The pages, their turning and the paper's touch: [`pdf.md`](pdf.md), [`workspace-paging.md`](workspace-paging.md).

- `PolkaPdfSession.swift`: `PolkaPdfSession`, holds and wires `pdf` (`PdfController`), `panels`, `told` and the shared
  `Metronome` for the piece (`appeared`; `disappeared`, which writes the project file, for «По дате открытия»); `turn(forward:)` for the arrows and VoiceOver, `paperTouched`,
  `startSightReading` (`PageViewModel`'s concert mode, as over the notes; E-pdf-34);
  `go(to:)` for a page chosen; the pure rules `next` (the page an arrow brings), `landing` (the pages a chosen one opens), `numbers` («1–2»).
- `PolkaPdfPencil.swift`: the pencil on a PDF (#1304): the session's `pencil`, `take`, `turnPencil`, and what stands over the shelf (`PolkaPdfFoot`: the map and
  what is told). The stylus there: `Workspace/PdfStylus`. Tests: `PdfStylusTests`.
- `PolkaPdfScreen.swift`: `PolkaPdfScreen` in `PolkaPdfFrame` (`PolkaPieceFrame` with `fills`), its top bar with «Ещё», told the
  screen's shape (`PolkaPdfRoom`), the pages with their one element for VoiceOver (`ml-pdf`), given the open panel (beside
  one, or in a narrow window, one page; E-pdf-23, 27), the notice.
- `PolkaPdfMore.swift` (PD-06): «Ещё»; its choices are `PdfViewModel`'s ([`pdf.md`](pdf.md)); «Эта пьеса» is the notes'
  own group, `PolkaPieceMorePiece` (`PolkaPieceMore.swift`).
- `PolkaPdfShelf.swift`: the shelf (`PolkaShelfRows`, `alone`: the places of the notes, what a PDF has not empty), `PolkaPdfTempo`, the metronome's
  tempo in beats a minute, «Инструменты». `PolkaPdfTools.swift` (IN-46): `PolkaPdfToolsPanel` (E-pdf-56) and `PolkaPdfTakesContents`, over the session's own
  `takes` (`PolkaTakes.wire(pdf:page:)`; E-pdf-57, 58). `PolkaPdfMap.swift` (`ml-pages-line`): the pages on the shared `PolkaMap` (E-pdf-13);
  `PolkaPdfSheetLead.swift` (the session's `sheet`): what of the pages shows, in pages (`inView`), and the pages led by the map and by the strip at
  their right edge (E-pdf-22), by the rule of `sheet-stretch.ts`.
- `PolkaPdfAllPages.swift` (PD-04, PD-05; E-pdf-24): `PolkaPdfContents`, whether the list of all the pages is open and
  their pictures (`Pdf/PdfPictures.swift`), the session's `contents`; `PolkaPdfGrid`, how they stand; the list, over the pages in `PolkaPdfSheet`.
- `PolkaPdfMetronome.swift` (PD-12, PD-13; E-pdf-29 to 31): `PolkaPdfMetronomePanel`, opened by the shelf's tempo: the tempo,
  tapped too (`Playback/TempoTaps.swift`), the beats, the click pattern and what is heard and seen of `Metronome.shared`.
- `PolkaPdfAway.swift` (PD-03; E-pdf-14, 32): `PolkaPdfAwayScreen`, a piece whose PDF is not on this iPad, shown by the root
  while `LibraryModel.away` is one (`AwayReason.isAway`); «Найти файл» is `AwayPrompt.find`.
- The notes read from it (#1133, #1429; PD-15 to PD-17, PD-19, PD-21, PD-22; E-pdf-35 to 40, 59, 60). `Workspace/PdfNotesReading.swift`:
  `PdfNotesReading`, the reading of one piece's PDF and the owner of its `step` (`look`, which asks the library's checks, `start`, `read` once its turn has come, `stop`; `opened` and
  `left` tell it whether the piece is on the screen, so the notes go into that piece or into its file), and
  `Workspace/PdfNotesReadings.swift`, the library browser's: the readings by the piece's file and project, asked for in the piece or in
  its row, which go on while it is left, one at a time (`Workspace/PdfNotesQueue.swift`), and stay until the notes
  that came are shown (`show`, through `PolkaPieceReopening`; `landing(of:)`, `landed`). `PolkaPdfNotes.swift`: what the screen is given of it, what swaps the
  piece for the one with notes (`PolkaPdfNotesFollow`).
  `PolkaPdfNotesWords.swift`, pure: the pages read and not, and the reasons, in words.
  `PolkaPdfNotesPanel.swift`: «Распознать ноты», opened and closed by the pair's «Распознать», open while they are read (`PolkaPdfNotesProgress`, shared
  with the pair; E-pdf-55). Pages only the scan server reads (B-77, B-78, B-140; E-pdf-62 to 66): `Workspace/PdfScanSending.swift`, `PdfScanSending`, the PDF sent, followed and
  deleted on the server, made by `PdfNotesReading.send(to:)`, and `PdfCheck.forServer`, which pages go; `PolkaScanSendDialog.swift`: what goes and what comes of it, shown before every
  sending, and `PolkaScanProgress`, each page with the server; `PolkaScanWords.swift`, their words and what sending needs first. A recording of such a piece is shown over its pages by `PolkaPdfScreen`.
- Tests: `PdfViewSettingsTests`, `PdfNotesReadingTests`, `PdfNotesQueueTests`, `PdfScanSendingTests`,
  `PolkaPdfTests`, the walk's `PolkaPdfUITests`, a turn's time in a hundred pages `SpeedUITests.testPdfPageTurn`, `PolkaPdfAllPagesTests`.

## The PDF of a piece with notes

Canvas PS-12 (#1134): «PDF | Ноты» (`PolkaSourcePair`) puts the PDF's pages over the notes' screen, as a recording's
screen, so the notes and their place live on under it, silent (`PolkaPieceScreen.cover`, `coverNotes(.pdf)`).

- `PolkaPieceLanding.swift`: `PolkaPieceLanding`, what a piece with notes shows first in place of them (a recording just
  added, the PDF its notes were just read from, or notes just made the main ones, `madeMain`), and `PolkaPieceLands`, which reads the piece's materials, shows it and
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

## The main notes and the others

Canvas B-23; brief 4.2.1, 4.13.4, 4.13.5 (#1444). A piece's phrases, bookmarks, fingers and pencil are in its main notes only
(music-core's `working`); the notes of another source open over them, looked at and listened to.

- `PolkaOtherNotes.swift`: `PolkaOtherNotes`, the screen's: opens them (`sources.notes.open`, `OpenPiece.shownOnly`) in a
  `PolkaPieceSession` of their own (`appearedShown`: nothing resumed, nothing kept) and closes their number (`forget`; `screenGone`, for those still on their way too); the same bar both ways,
  by its number (`seen`, `start(of:in:)`); `becomeMain`. `PolkaPieceMaterials.on` says what is on the screen.
- `PolkaOtherNotesScreen.swift`: their screen, a cover (`ScoreController.Cover.others`) with the notes' own frame, map, panels and shelf; what is
  kept with the main notes cannot be pressed and says why («Закладки», the pencil, the place's panel, `PolkaActReason.othersOpen`);
  `PolkaOtherNotesLine`, the line under the top bar (`ml-others-line`, `ml-others-make`).
- `PolkaMainNotes.swift`: `PolkaMainNotes`, the library root's, for the piece's screen goes meanwhile: `make` (writes the whole piece first, for it opens again from its file, `sources.makeWorking`
  through `SourcesController`, the piece opened again at the bar, `PolkaPieceLanding.madeMain`) and `bringBack`, the notice's «Вернуть»: the file as
  it was, or, with work done since (`PieceEdits.isWorked`), the notes changed places once more.
  `PolkaPieceSession.onlyInMain`: what a control of the main notes alone tells at a touch. What follows the music is music-core's (VIEW-11).
- Tests: `PolkaOtherNotesTests`, `PolkaPieceMaterialsTests`.

## The contract others may rely on

- The panels go and come back by `PolkaPieceTools.panels` alone ([polka-shared](polka-shared.md), `PolkaPanelsAway`): a
  touch of the empty paper, which the notes' page tells and in the panel «Падающие ноты» the lanes' (`blankTapped` of either), or two places side by side (the compared places' page tells it, `PolkaLabelledPlaces.paper`), not while a finger writes with a pencil's
  tool (`PolkaPencil.takesPaper`) and only once what lies on top is closed (`PolkaPanelsFollow` names it, BP-01), or
  `hide` («Ещё», the sheet's action of `PolkaSheetElement`, the notes' one element for VoiceOver and Switch Control); Esc and Cmd+. bring them back (`PolkaPieceSession.leaving`, asked by `TurningWebView`).
  `PolkaAwayFoot` is what stands at the foot of the screen meanwhile, over the notes and over a PDF: what is told now
  (`PolkaPieceTells`, BP-08; `PolkaAwayTold` tells a failed take or sound there) and `PolkaPaperHint`, the first time's words. What is open stays its owner's while they are away; `PolkaPanelsFollow.swift` takes the place's rings and an answer's off with them
  and brings them back when something opens. A screen that must be seen whole calls `bringBack`.
- One layout: a screen of a piece is `PolkaPieceFrame` with its slots filled, never a second copy of the layout.
  `PolkaSessionNotice` is the notice of either screen (`PolkaNoticeWait` posts it to VoiceOver and waits the kit's time).
- The screen draws, the session decides: a later lane adds its shelf items to `PolkaPieceShelf`, its top bar controls
  beside «Ещё» (`PolkaPieceHeader`), its rows to `PolkaPieceMore` and its panel (the screen's `Panel`) without a second
  owner of the place, the sound or the pages.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The session: the notice, the piece's end, whether the sound plays or failed, «Такт до места»
(`leadBar`, never kept: Andrei's answer 4 of 17.12), the zoom shown. `PolkaPieceMaterials`: the piece's sources and which one is
on the screen. The screen: the open panel (`open`, a `PolkaOpenPanel`, kept through a turn; the place's, `Panel.place`, is the shelf's popover, never in the frame; while it is open the place's
edges show their handles, `ScoreController.placeHandles`, the page's `input.placeHandles`) and which dialog shows (`Dialog`); the header: whether «Ещё»
is open. Sight-reading is `PageViewModel`'s concert mode (for the piece open, never kept: brief 4.2.11), the tempo and
the ramp `TempoSetting`'s. The place, the sound's position and the pages stay their models' (`SelectionModel`,
`Player`, `ScoreController.pages`).

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet; the stage-1 draft's journeys `turn` and `half-page` in
`tests/ipad/MotiffLabScreens/ScreensUITests.swift` and `PolkaOpeningUITests.swift` (a piece as it was left) walk it. Speed: `SpeedUITests.swift`. Tests:
`tests/ipad/MotiffLabScreens/PolkaPieceUITests.swift`, `PolkaShelfUITests.swift` (the place still in the middle, the hands always there, the metronome by one touch), `MotiffLabTests/PolkaPieceJoinTests.swift` (the lead bar and the added bar), `PolkaShelfLayoutTests.swift` (where the shelf's groups stand at every width), `PolkaPlaceAtCursorTests.swift` (what is offered at the cursor and when it changes, the arrows, the middle's words), `PolkaShelfTests.swift` (the lead bar in the place, the hands, the handles' rule, the bookmark's words), `PolkaMapTests.swift` (the frame under the finger, the brackets, the sign's side, the strip at the edge), `PolkaPieceLeafingTests.swift` (pages or phrases), `PolkaPdfLineTests.swift` (a PDF's map),
`PolkaPiecePhrasesTests.swift` (the phrases' names, the rows of «Фразы», the two marked, the bars that differ, an excerpt's request and page, the pencil's first-open line), `PolkaPlacePhraseTests.swift` (a place made a phrase, a phrase taken away and back),
`PolkaHiddenNotesTests.swift` (what the shelf says, the own phrase's name, the hints offered, the shelf's items), `TakesStoreTests.swift` (the takes kept and how a row says when), `PolkaTakesTests.swift` (pause, stop, again and delete from the plaque), `PolkaTakeGoesOnTests.swift` (a take as panels open and close), `PolkaTakeGroupsTests.swift` (a place's own takes, those inside it, their captions, when the plaque stands),
`PolkaChordRoundTests.swift` (the kept answer, the player's request, now and next, the page's marks, the panel's words), `PolkaWorkTraceTests.swift` (the kept path, the stretches, their lines with no count, the touch, heard whole),
`PolkaPieceCursorTests.swift` (the one cursor, `PolkaCursorReturn`), `PolkaPieceLeavingTests.swift` (the card of the piece left), `PolkaPanelLayoutTests.swift`, `PlaceSelectionTests.swift`
(`InputRules.Gestures.kit`), `tests/shared/selection-places.test.mjs` and `selection-place-layer.test.mjs` (the `touch` rule).
