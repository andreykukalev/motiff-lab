# Code map: iPad `Workspace/PolkaPiece/` (the piece screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaPiece`. Version 2.0's piece screen (0041, stage 1), built of the kit
([polka-kit](polka-kit.md)) on the kept layer (`docs/v20-kept-layer.md`). Since the cutover it is the app's only piece screen.

## Files

- The way in: the library of «Полка» opens the piece on this screen and its «Библиотека» comes back to it
  ([polka-library](polka-library.md), `PolkaLibraryRoot`, which also passes `-ml-polka-panel`'s sample panel).
- `PolkaPieceSession.swift`: the open piece's `ScoreController` (`mode: .select, gestures: .kit`, one web view while
  the piece is open, `Web/score.html`) and `Player`, wired as the playback model asks (`wire`: a tap sets the
  sound's position, the place is what plays, the page's one cursor follows: `syncPlayheads` sends what sounds, the bar
  before the place while it sounds (`PlayheadsShown.lead`) and the held cursor's words, `heldWords`); the one cursor (17.12, C-03): the model gets how the
  place changed (`placeChange` of `SelectionModel.changed`), a new place is told with «Вернуть прежнее»
  (`tellNewPlace`, `newPlaceWords`: from the bar before while «Такт до места» sounds it), which brings back the place
  and the cursor where it stood (`bringBack`, `Notice.cursor`), a place cleared too; a notice whose way back would take
  back another place goes as the place changes (`Notice.made`); the notice over the shelf (`show`), «Такт до места»'s
  switch (`leadBar`, `toggleLeadBar`, beside its one writer), the bar moves that stand for the gestures (`moveEdge`,
  `moveSound`, `chooseSoundBar`, `chooseBar`: a new place as a double tap makes it, `turn`), the probe's ` tick= loop=
  playing= sounds=` (`ScreensProbe.sound`, Debug), the
  stretch in view for the strip, and the player's state the shelf shows (`ready`, `repeating`, `hands`, `handsApart`;
  the shelf does not observe the player's position reports).
- `PolkaPiecePlaying.swift`: the shelf's playing: «Повтор» (`PlaybackModel` Цикл), «Такт до места» (what sounds,
  `whatSounds`/`sounding`, the place with the bar before it, handed to the model as its selection; the place unchanged),
  «Добавить такт N» (`growth`, `addBar`, a press at a time, `addingBar`; `tellAdded`: one bar at the place's end, refused
  at the piece's end and at `ScoreSelection.mostBars`, told with «Убрать такт N»), the arrows only with an own phrase
  chosen (`ownPhrase`, by the own phrases), the ramp (`TempoSetting`, `Player.startRamp`), and their notices (the ramp's
  steps and its stop, the visit resumed, B-105).
- `PolkaPieceReading.swift`: the reading: the pinch's zoom (KVO on the web view's `zoomScale`) and «Обычный размер»,
  «Вернуться к курсору» (`returnToPlay`), the bars even or dense (`score.evenBars`, engraved again at the place in view), half a page
  turned (`ScoreController.aheadArea`), sight-reading on and off (`PageViewModel`'s concert mode).
- `PolkaPieceLife.swift`: the sound loaded and the resume point read as the screen opens; the resume point and the
  project file written as the app leaves it and as it goes (re-homed from `ScoreWorkspaceLife`); the resume notice;
  `coverNotes`, as a recording of the piece opens over the notes and as they show again: the notes' sound stops,
  and `ScoreController.covered` is written, there alone.
- `PolkaPieceMaterials.swift` (stage 2; canvas B-10, B-75's notes and recordings): `PolkaPieceMaterials`, the piece's
  recordings read from `sources.layers` once the notes have landed (`OriginalSounds.request`; neither removed nor
  hidden) and which of them is shown over the notes
  (`shown`; `show(recording:)` and `showNotes` mark `view-switch`); the names the menu says. `PolkaMaterialsButton`,
  the top bar's button with its short menu of the notes and the recordings, in both screens' top bars, shown only
  when the piece has notes and a recording. The rest of B-75 (PDF, a scan, the versions of the notes) is later.
- `PolkaPieceDetails.swift`: what the library's root gives the screen for «Сведения о пьесе» of its piece (Andrei,
  2026-12-16): the title and composer of the piece's line in the library, for the top bar (a new title engraves the
  notes again under it, `PolkaPieceSession.retitled`), the way to open the library's dialog over the screen, and what
  the library tells over the shelf (a piece that would not be deleted).
- `PolkaPieceFrame.swift`: the piece screen's one layout, for the notes' screen and the recording's
  ([polka-recording](polka-recording.md)): `PolkaPieceFrame` with six slots (`header`, `content`, `panel`, `strip`,
  `shelf`, `over`), one layout for both orientations (top bar, content, strip, shelf; the panel beside the content in
  landscape, under it in portrait), so the content's view stays through a turn. It owns the popover host, the room the panel leaves (`PolkaPiecePanelLayout`) and the rule that only the
  screen under `over` ignores the keyboard; it holds no state (`turned` tells the shape). `covered`, it builds the
  content alone, where it stands. Beside it, the one place
  of a screen's notice: `PolkaPieceOverFoot` (what stands over the foot of the content, above the shelf, `md` from the
  edges) and `PolkaPieceTold` (a session's notice with its way back, by the name it gives, `back`, as «Убрать такт N», else «Вернуть прежнее», or with another action the session offers, `offer`), which the notes' screen lays over the notes
  (`PolkaPieceOverNotes`) and the recording's over its wave.
- `PolkaPieceScreen.swift`: the notes' screen on the frame, and over it, as a sibling frame, the recording's screen
  ([polka-recording](polka-recording.md)) of the recording chosen among the materials, or of the one just added
  from outside (`landing`, [polka-intake](polka-intake.md): the materials are read again and it is shown, once): the notes stay alive under it
  (their web view is made once, in its place), with nothing else of their screen built (the frame's `covered`: no
  top bar, strip, shelf, panel or element over the notes, so VoiceOver and the UI tests, which read hidden elements
  too, find none), taking no touch, their sound stopped and their page covered
  (`PolkaPieceSession.coverNotes`, from `materials.shown` alone: a covered page takes no key and turns nothing,
  `ScoreController.covered`); the library's notice is told by the screen on top only; and «К нотам» only takes the
  recording's screen away. The notes: the web view in `content`,
  `PolkaPieceStrip`, `PolkaPieceShelf`; the page told the view for the shape and concert mode; in sight-reading
  only the notes (`bare`). Its dialogs («Что делает касание», «Свой темп»: `Dialog`) are the frame's `over`, so a
  dialog with a field moves into the room the keyboard leaves and the notes keep their shape.
- `PolkaPieceTopBar.swift` (`PolkaPieceTopBar`, the title in the middle between the back button and the controls, with
  `badge` for the recording's «Запись»; and `PolkaPieceHeader`: what is known of the piece beside its title, from the
  kept models; «Ещё»), `PolkaPieceMore.swift` («Ещё», B-102: how the pages go, «Размер» for the screen's shape
  (`PageViewSettings.sizes(landscape:)`, shown while the pages turn and are the A4 ones), «Полстраницы вперёд» (shown
  where a half page comes, `PageViewSettings.Shown.aheadComes`), the
  bars, the notes' size, «Игра с листа», «Сведения о пьесе», «Что делает касание»; one grid, so the choices share a column, a
  rule over every row; `PolkaMoreButton`, the button with its popover, and `PolkaMoreItem`, a row that opens what it
  names, an arrow at its end, both the recording's screen's too), `PolkaTouchGuide.swift` (B-70, brief 4.2.15: the
  dialog over the screen, the library's `PolkaLibraryDialog`, listing `PolkaTouch`, the touches that act in this stage,
  each with its words; a later stage adds its cases, and the stylus' modes theirs),
  `PolkaPieceNotes.swift` (the web view and its VoiceOver elements: the notes with the gestures' actions, the bars in
  view, the place's edges over their handles and «Курсор звука» over its line, `PolkaSoundCursorElement`, the one that
  observes the player, its value the bar, adjustable a bar at a time),
  `PolkaPieceOverNotes.swift` (over the notes' edges: «Вернуться к курсору · такт N» whenever the cursor is out of
  sight, playing or not, C-07, why the page does not follow only while playing; the zoom's notice, the session's notice
  above the shelf (or «Звук загружается», B-14), the page in view with its turn buttons (`PolkaPieceSession.pagesInView`,
  sight-reading's words too), the two halves' plates at the seam), `PolkaSightReading.swift` (B-27: the cover that turns
  by a tap or a swipe; the kit's exit slider at the top's middle, slid to its end, leaves, D-01…D-03; VoiceOver's
  escape too), `PolkaPieceStrip.swift` (the overview strip, 17.12,
  C-01…C-08: the whole piece in one line, 48 high, light; at its left the place and what sounds in words, in its middle
  the track with the place, the bar before it hatched (`PolkaLeadBarStripes`, `lead-bar-stripe`), the window of the stretch in view and the one red cursor, at its
  right the cursor's bar of the piece's; a touch or a drag scrolls the notes and moves neither the cursor nor the place;
  VoiceOver «Обзор пьесы», the bars on screen, a screen a step; the stretch in view is read as the pages move and once
  they are drawn, `ScoreController.$shown`), `PolkaStripWords.swift` (its words from the bars alone, pure:
  `PolkaStripWords`, the cursor before, inside or after what sounds), `PolkaPieceShelf.swift` (B-62 to B-66, C-04, C-05:
  place block with the arrows only for an own phrase, Play, «Повтор», «Такт до места», «Добавить такт N» (the kit's wide
  `PolkaShelfItem` with its second line, unavailable with why), the tempo, the hands, in the kit's `PolkaShelfRows`),
  `PolkaSpeedControl.swift` (the speed of either screen's shelf, kit rules «Скорость», R-05: `PolkaTempo` with − and + by
  `PolkaBehavior.speedStep` (`behavior.speed-step`), held faster, and the number's popover, `size.speed-popover` wide:
  value (`typography.speed-value`) and beat, presets (`typography.preset`), slider with its ticks, hint, the screen's
  `extra`; the speed is the caller's binding), `PolkaPieceSpeed.swift` (the notes' `extra`: «Ввести свой», the ramp
  «Ускорять по кругу», the piece's tempo on one line in the note the meter counts, `pieceLine` with
  `TempoReading.countedText`, «Темп пьесы: ♩ = 72 · из нот», «𝅗𝅥» and halves in 2/2; it replaced the side panel «Скорость»), `PolkaOwnTempo.swift` («Свой темп»:
  the dialog with one number field in the piece's beat, the docked keyboard on its digits when touched, its percent or the bound it passed beside it, `OwnTempo`, and under it in 2/2 and 3/2 the quarters in halves, `TempoReading.halves` from `halfBeat`, the first bar's `beatTicks`),
  `PolkaPiecePanelHost.swift` (`PolkaPiecePanelLayout`: where a panel stands, its portrait height by `PolkaPanelHeight`:
  normal, high, dragged; the grab handle and «Выше или ниже»; an optional `footer` that stays under the scrolled
  content, «Звук записи»'s «Вернуть как в записи»), `PolkaPiecePlaceLine.swift` (the bars and systems from the
  page's `frames`; the system with the place, which the high panel leaves above it and the notes scroll to their top).
- `PolkaSpeed.swift`: the `os_signpost` intervals of `docs/performance-baseline.md` («2.0 stage 1»; subsystem
  `lab.motiff`, category `speed`), the library's too: `tap`, `page-turn`, `play.sound`, `panel.first-frame` (a panel,
  «Ещё» and «Что делает касание»), `rotation.blank-frame`, `library.first-frame`, `library-search`, and `open-piece`, begun by the library's
  `open` (`beginOpening`) and ended by `PolkaPieceSession.pagesMoved` when the first page is engraved (`endOpening`),
  or by `PolkaRecordingSession.open` when a recording's Play can answer; stage 2's `zoom` (a step of the
  recording's wave) and `view-switch` (the notes and a recording of the piece changing places: `beginOpening` takes
  the name of the interval it begins), and `intake-choice` and `video.first-wave` of a recording that comes from
  outside ([polka-intake](polka-intake.md)).
  `SpeedUITests` measures each through `XCTOSSignpostMetric`.
- The accessibility ids the walk and the speed tests find: `ml-notes` (the notes), `ml-shelf`, `ml-strip` (its value
  the stretch in view), `ml-panel`, `ml-page` (the page counter), `ml-materials` with its rows `ml-materials-notes`
  and `ml-materials-recording`.
- The words: `polkaPiece.*` in `Workspace/Words/Workspace.{en,ru}.json`. The page: `src/ipad/App/Web/score.html`
  and `score.css` (the stage-1 marks in the kit's look, every value a `--polka-*` token, the other marks hidden).

## The contract others may rely on

- One layout: a screen of a piece is `PolkaPieceFrame` with its slots filled, never a second copy of the layout.
  `PolkaPieceSession.Notice` is the notice of either screen (`announce(thenExpireOver:)` posts it to VoiceOver and starts the wait of the kit's time).
- The screen draws, the session decides: a later lane adds its shelf items to `PolkaPieceShelf`, its top bar controls
  beside «Ещё» (`PolkaPieceHeader`), its rows to `PolkaPieceMore` and its panel (the screen's `Panel`) without a second
  owner of the place, the sound or the pages.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The session: the notice, the stretch in view, whether the sound plays or failed, the resume point's id, «Такт до места»
(`leadBar`, never kept: Andrei's answer 4 of 17.12), the zoom shown. `PolkaPieceMaterials`: the piece's recordings and which one is
shown over the notes. The screen: the open panel, its portrait height as chosen (kept
through a turn), the place's system height last read and which dialog shows (`Dialog`); the header: whether «Ещё»
is open. Sight-reading is `PageViewModel`'s concert mode (for the piece open, never kept: brief 4.2.11), the tempo and
the ramp `TempoSetting`'s. The place, the sound's position and the pages stay their models' (`SelectionModel`,
`Player`, `ScoreController.pages`).

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet; the stage-1 draft's journeys `resume`, `turn` and `half-page` in
`tests/ipad/MotiffLabScreens/ScreensUITests.swift` walk it. Speed: `SpeedUITests.swift`. Tests:
`tests/ipad/MotiffLabScreens/PolkaPieceUITests.swift`, `MotiffLabTests/PolkaPieceJoinTests.swift` (the lead bar and the added bar), `PolkaStripWordsTests.swift` (the strip's words),
`PolkaPieceCursorTests.swift` (the one cursor), `PolkaPanelLayoutTests.swift`, `PlaceSelectionTests.swift`
(`InputRules.Gestures.kit`), `tests/shared/selection-places.test.mjs` and `selection-place-layer.test.mjs` (the `touch` rule).
