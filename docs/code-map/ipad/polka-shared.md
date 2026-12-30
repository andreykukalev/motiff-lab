# Code map: iPad `Workspace/PolkaShared/` (what the screens of «Полка» share)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaShared`. The parts that more than one screen of «Полка» uses, and that are
more than the kit's components ([polka-kit](polka-kit.md), `Platform/Polka`, which knows no screen): the frame of a
piece's screen, its top bar, panel, «Ещё» and notice, which the notes' screen ([polka-piece](polka-piece.md)) and the
recording's ([polka-recording](polka-recording.md)) both stand on; the dialog and its fields, which every screen opens;
what a file that made no piece is told, which the library ([polka-library](polka-library.md)) and a file that comes
from another app ([polka-intake](polka-intake.md)) both say.

## Which screen may use which

The screens stand in a line, and each may use only the screens after it (`IPAD_FOLDER_USES` in
`tools/quality/dependencies.mjs`, `governance/quality/README.md`; the `dependencies` check fails on any other use):
`PolkaLibrary` (the app's root: it opens the rest), `PolkaIntake` (a file that comes in: it may show the notes'
session and the recording's wave), `PolkaPiece` (the notes' screen: it lays the recording's over itself),
`PolkaRecording`, and last this folder, which uses no screen and none of `Workspace`'s own files. A part a second screen needs comes here, never into the
screen that had it first; a part every app could use and that knows nothing of a piece goes into the kit instead.

## Files

- `PolkaPanelHeading.swift`: a section's name before a rule in a panel (the rhythm's, the metronome's, the chords', the
  takes'), with how many stand under it (`count`) and its words for VoiceOver where it writes bars (`spoken`).
- `PolkaAccountWindows.swift`: `PolkaAccountWindows`, the one owner of what stands over the app about the account: the small
  window (`window`: the sign-in's forms or who is signed in, by `open`), «Настройки» (`openSettings(on:)`, the part they open on, a `PolkaSettingsSection`) and who has just signed in
  (`welcome`, told by the screen shown). The library's root makes it, every screen reads it from the environment, and
  `PolkaAccountWindowsHost` ([polka-library](polka-library.md)) draws it. `PolkaAccountButton.swift`: `PolkaAccountStanding`, the
  button's words and what VoiceOver says (nobody, signed in, expired), and `PolkaMoreFoot`, the foot of «Ещё» of the notes and of
  a PDF (AC-01, AC-02). `PolkaProfilePhoto.swift`: the photo or initials at any size. Test: `PolkaAccountWindowsTests`.
- `PolkaPieceFrame.swift`: the piece screen's one layout, for the notes' screen and the recording's
  ([polka-recording](polka-recording.md)): `PolkaPieceFrame` with six slots (`header`, `content`, `panel`, `strip`,
  `shelf`, `over`), one layout for both orientations (top bar, content, strip, shelf; the panel beside the content however
  the iPad is held, or a window over the content, the same view in both; the content keeps `strip-rest` of room for the strip, which is laid over its foot
  above the shelf, so the strip opening moves nothing), so the content's view stays through a turn. It owns the popover host, the room the panel leaves (`PolkaPiecePanelLayout`) and the rule that only the
  screen under `over` ignores the keyboard; it holds no state (`turned` tells the shape). `covered`, it builds the
  content alone, where it stands. Beside it, the one place
  of a screen's notice: `PolkaPieceOverFoot` (what stands at the foot of the content, above the shelf, from its lower left
  corner, `lift` higher while the strip is open) and `PolkaPieceTold` (a session's notice with its (i) and its way back, by the name it gives, `back`, as «Убрать такт N», else «Вернуть», or with another action the session offers, `offer`), which the notes' screen lays on the strip's line
  (`PolkaPieceLine`) and the recording's over its wave. While the panels are `away` every slot but the content stays
  laid out, unseen and untouched (`polkaAway`; what is told stands at the clean paper's foot then,
  `PolkaAwayFoot`), clean paper over it, so the notes keep their place; an open panel is kept as it is and the notes have its
  room (BP-02); a content
  that is all paper (`fills`, a PDF's) takes the whole screen meanwhile, under the system's bars too (PS-14), but what `clear` leaves free at its ends (sight-reading's slider and numbers). The frame measures the shelf's height as the shelf lays itself out (one row, or more where it folds).
- `PolkaStatusBar.swift`: `polkaStatusBarOnPage`, the time and the battery dark while the frame's screen is the white page in
  the dark theme (E-page-white-2), by a clear window over the app's that takes no touch (`PolkaStatusBarWindow`), there
  only meanwhile. Test: `PolkaPageTests`.
- `PolkaPanelsAway.swift` (kit rules, «Скрыть панели»; brief 4.2.16; PS-13…PS-15): `PolkaPanelsAway`, the one owner of
  whether the panels are away (`hide`, `bringBack`; no mode, never kept), which the notes' tools hold
  (`PolkaPieceTools.panels`), and of what a touch of the paper does (`paperTouched`: the keyboard, then what the notes'
  screen named in `onTop`, closes before any panel goes, BP-01); `PolkaPanelsReader`, which draws a screen by it without telling its session;
  `PolkaCleanPaper`, the paper where a panel was (a `SheetTouch` hears it, so the stylus does not touch it); `polkaAway` (in a list not touched either, `polkaPutAway`) and the environment's `polkaPanelsAway`, by which the top bar
  leaves only the count. Test: `PolkaPanelsAwayTests`.
- `PolkaSessionNotice.swift`: `PolkaTold`, the notice a piece screen shows now with its wait, the one that waits for the panels (`waits`, `panels`) and what the one before it still had to say (`saidOn`; `show`, `close`,
  `setRead`), the one owner of both, which the notes' session holds; `PolkaSessionNotice`, a session's notice above the shelf (kit, «Уведомление»): its two to four words, what explains them (`detail`, the notice's (i)),
  the way back and its name, the cursor and the place it takes back, or `offer`, the one action of a notice that is no
  place's (`Offer`: the phrases' Undo, a label put back, kept digits taken back, `choosePlace`, «Выбрать фразу N» or «Выбрать
  строку N–M» of «Место не выбрано», `noPlace`; the screen's `PolkaPieceTells` does it); `PolkaPieceSession` and `PolkaRecordingSession`
  each hold one and `PolkaPieceTold` draws it. `PolkaNoticeWait`: tells it to VoiceOver and times it out
  (`PolkaNotice.shownFor`), the wait stopped while the notice's (i) is open (E-pupitr-rest-1; `PolkaNoticeTests`).
- `PolkaStripOpening.swift`: `PolkaStripOpening`, the pure rule of when the whole-piece strip is open (kit «Лист на
  пюпитре», brief 6.8.4 item 13, Andrei's answers 6 of 21.12 and 5 and 6 of 23.12: `after(_:from:panelOpen:)`: a touch opens it until a touch
  beside it or `strip-closes` without one; opened by the app (`Hold`: a jump that left the cursor out of
  sight, a label's walk, «Место не выбрано») it stays until a choice, Play or a touch beside, and as the piece opened
  until a choice or Play alone, open again after a panel; never by the cursor leaving the screen, never with a panel
  open), and `PolkaStripModel`, its one owner in each session (`take`, `panel(open:)`, `touchBegan` with `takeClosing`, whether the
  touch now lifted closed it; the time is not counted while
  VoiceOver runs; `tap` marked as it opens).
- `PolkaStrip.swift`: `PolkaStrip`, the strip's shell for the notes and the recording: thin, the screen's `track` alone,
  a button that takes a touch `line-catch` over it too (`PolkaReach`); open, over the track one `PolkaStripLine`, `PolkaStripPages` (the pages in view
  between the kit's visible turn buttons) and at most one `PolkaStripCue` (the kit's `size.cue` capsule), or in the line's place at the left the caller's
  `PolkaStripAction`s (the one offered: a title, what it makes, an icon or a sign), and after the pages the one `last` action that always ends the line («Фразы»); it watches
  the touches beside it without taking them (`TouchesBegan`, [platform](platform.md)) and tells how far it covers the
  content over its thin one (`covers`); VoiceOver: the track `ml-strip`,
  opened by its action, closed by the escape or «Свернуть карту».
- `PolkaNotesExcerpt.swift`: bars of the piece engraved on their own: `PolkaNotesExcerpt` (`request`: `notation` with
  `bars`, `staff: top` for a row's start, the key shown; `options`, the Reference's layout at its own scales; `engrave`
  in `MusicCore.run`; `page`, the HTML the view loads from `Web/` with `excerpt.css` and `excerpt.js` and
  the bars to frame), `PolkaNotesExcerptView` (a transparent web view that takes no touch and is hidden from
  VoiceOver, loaded again only when its page changes; live only for two places side by side), `PolkaEngravedBars` (a
  place engraved as it comes, across the width it has).
- `PolkaExcerptImages.swift`: a list's starts in notes as pictures (docs/performance.md): `PolkaExcerptImages`, owned by
  the screen's session (`PolkaPiecePhrases.excerpts`), engraves each `Key` (piece, notes' version, bars, key)
  once in `MusicCore.run`, one at a time, has the score's page draw it (`ScorePage` `excerptPicture`, the web view the
  screen already shows, called once it is ready; a web view of its own, called as its navigation ended, gave no picture on the iPad) and keeps the
  image; an older notes' version is forgotten, and a start the page did not draw is asked again. `PolkaExcerptStart` is the row's `Image`, cut at
  `phrase-row-notes`. Rule: a row never makes a web view or engraves.
- `PolkaPicturesPage.swift`: the page that draws those pictures where no score is on the screen (the library's list of
  a label's places): a small web view of `Web/pictures.html` (`pictures.js`: the score page's `excerptPicture` alone),
  its `images`, and `PolkaPicturesPageView`, which stands in the screen showing nothing.
  A call waits for the page to say «ready» (message handler `pictures`), never for WebKit's end of the navigation.
- `PolkaPlacesCompare.swift`: two places side by side (F-07, B-21; later T-05): `PolkaComparedPlace` (plain values, so
  any screen can fill it), `PlacesCompareAnswer.read` (`places.compare`), `other`, `alone` and `framed` (which bars of
  each place differ, pure), `PolkaPlacesCompare` (each place's hand number, name, bars, Play of `compare-play`, notes
  with the differing bars framed and named under them; the card of music-core's count, no reading of why). Its empty paper
  is `paper` (`PolkaCleanPaper` behind it all), and `panels` put away take the Plays, the fact and «Открыть в пьесе» (BP-07);
  tests `PolkaPlacesCompareTests.swift`.
  2.0 PR 8, T-05: a place carries its own `piece` (nil while it opens), `detail`, `open` and `semitones`; with
  `choose` given the places are a label's (`labelled`): each under its piece's title with «Открыть в пьесе», its notes
  in a card a touch chooses, the chosen one lit and «звучит», no Play of their own and no fact.
- `PolkaLabels.swift` (2.0 PR 8, «Метки приёмов»): the rules the screens share, pure: `PolkaLabelWords` (`nameLimit`
  40, `limited`, `sign`: two names by a dot then «+N», `day`: «14 дек.»), `PolkaLabelWalk` (the label, the order, the
  place stood at; `holds`), `PolkaLabelPair` (T-05's two places and the chosen one), `PolkaLabelArrival` (how a piece
  is opened from a label), `PolkaLabelLinks` (what the root gives a piece's screen: the catalogue, the arrival, the
  list of a label, a place of another piece).
- `PolkaLabelPicker.swift` (T-01): `PolkaLabelChip` (a name by hand; on the place, checked), `PolkaLabelPicker` (the
  popover «Метка приёма»: the place's labels, then the names last used, `offered`, at most `recentShown`; typed in its
  field, what music-core's search finds, then «Создать «…»»; Return puts or creates). `PolkaStrip` takes `leading`, the action before its line («К списку»);
  `PolkaSessionNotice.Offer.putLabelBack`, «Метка снята» with «Вернуть». Tests: `PolkaLabelRulesTests.swift`.
- `PolkaPieceTopBar.swift`: `PolkaPieceTopBar` (NT-01, B-75): the way out (`PolkaTopBarWay`, IN-03: the books and
  «Библиотека» at the left on the notes, a PDF and a recording, the word from 760 wide; or the × at the right of what stands in the notes' place), the `pair` right after it
  (`PolkaSourcePair`; one button under 700, one with the title under 500), the title with its `composer`, which alone is cut when long (whole for VoiceOver and a pointer), in the
  middle of the whole bar or, under 1000, right after the pair (`PolkaTopBarRow`; E-pdf-21, E-toprow-3), with
  `plate`, the screen's state on a light plate («Крупно», «Фраза 3 спрятана»); `PolkaBarPlace`, the empty place of a control a screen has not; the notes fill it in `PolkaPieceHeader` ([polka-piece](polka-piece.md)), the
  PDF and the recording in their screens. While a count goes (`counting`) its beats lie over the title's room:
- `PolkaCountBeats.swift` (PS-06; brief 4.4.16): `PolkaCountCover` over the title, `PolkaCountBeats` the beats bar by bar, the
  sounding one on brass, where they do not fit the bar counted or that beat alone; hidden from VoiceOver, no animation. It observes `CountInBeats` ([playback](playback.md)) alone, so the bar is not drawn again with a beat.
- `PolkaMore.swift`: `PolkaMoreButton` («Ещё» at a top bar's end with its popover; `panel.first-frame` marked),
  `PolkaMoreGroups` (the two groups side by side, one under the other in a narrow window), `PolkaMoreRow` and
  `PolkaMoreChoice` (its rows), `PolkaMoreHeading`, `PolkaMoreItem` (a row that closes it and opens what it names, an arrow at its end; `nodata`
  while it cannot act). The notes'
  «Ещё» itself is `PolkaPieceMore`, a PDF's `PolkaPdfMore`, the recording's is in its screen.
- `PolkaMissingLine.swift`: `PolkaMissingLine`, the one look of «what is missing» on every screen (brief 7.1 rule 19;
  kit, «Работа музыканта как опора»; O-08): two to four words in `typography.lacking` after the `nodata` sign and,
  where the screen has one, the action right under them. Never a second look beside it: a new «missing» state uses it.
  Words: `PolkaMissingWordsTests.swift`.
- `PolkaPiecePanelHost.swift`: `PolkaPiecePanelLayout`: where a panel stands: `side`, its width beside the notes (376,
  or 320 under `panelWideFrom`), nil where they would keep less than `PolkaSize.notesWidthMin` of the glass and it is a window
  (E-polka-panel-7). `EnvironmentValues.polkaPanelLeave`: takes a window away from what it covers, set by the frame, nil at
  the side; what in a panel shows something in the notes performs it (E-polka-panel-8). `EnvironmentValues.polkaPanelBack`: the way to the panel
  this one was opened from, set by the notes' screen for every tool (`Panel.stepBack`) and drawn in the row under its header or a
  window's bar (E-polka-panel-20). `PolkaPiecePanelHost`: the kit's panel with its
  header or, in a window, `PolkaPanelWindowBar`, which pulls it down ([polka-kit](polka-kit.md), `PolkaWindow.swift`); `left` is what the panel does as the window closes; `row`, the line under the header (the place's by default);
  an optional `footer` that stays under the scrolled
  content, «Звук записи»'s «Вернуть как в записи».
- `PolkaPanelsMemory.swift`: how an open piece's panels were left (IN-02, E-polka-panel-21). `PolkaPanelsMemory`: one for a piece, put
  over its screen by the library's root (`PolkaRemembersPanels`), so the notes, the PDF and the recordings share it; `PolkaPanelLeft`, one panel's: its
  scroll, what is opened out in it, what it showed last. A screen gives a panel its own by `polkaPanelLeft(_:at:)`, with the place if it is about one (one seen stands as the place changes); `@PolkaLeftOpen("name")`
  is a panel's flag kept there, in place of a `@State`; `PolkaPanelScroll`, under the content in `PolkaPiecePanelHost`, keeps the scroll and brings it back.
- `PolkaPieceSource.swift` (B-75; #1438): `PolkaPieceSource`, one of the piece's sources (PDF, photos, recording, notes alone) and the pure rule
  `all(_:document:notes:)` that works them out from music-core's `SourceLayers`; `SourceLayers(expected:)`, the same from the piece's summary for the first frame.
- `PolkaPieceMaterials.swift`: `PolkaPieceMaterials`, the piece's sources (`sources`, read from `sources.layers` once the screen has landed) and which of them
  is on the screen, itself or its notes (`on`, its one owner: `.notes`, `.pdf`, `.recording`; `choose`, `showOriginal`, `show(recording:)`, `showPdf` and `showNotes` mark `view-switch`;
  `opensPdf` and `leavesPdf` are `PolkaPdfBeside`'s, `opensRead` and the reading, `PolkaNotesReading`, a PDF-only piece's); `notes(of:)`, the state of a source's notes, `why`, why they
  cannot be had, `pages`, the bars its PDF's pages start with; the words of the pair and the list.
- `PolkaSourceSwitch.swift`: `PolkaSourcePair`, «PDF | Ноты» of the open source in every piece's top bar (`ml-source-pdf`, `ml-source-recording`, `ml-source-notes`; the arrow
  `ml-sources`), `PolkaSourceNotesTab`, its second button («Ноты», «Распознать», «Ноты: 3 из 5»), `PolkaSourceButton`, the one button of a narrow window, `PolkaSourcePlate`.
  `PolkaSourceList.swift`: the list of sources (`ml-source-row-pdf`, `-recording`, `-notes`), from the arrow, from «Материалы пьесы» in «Ещё» and, with the two sides over it, from the one button.
  `PolkaPdfNotesProgress.swift`: how far the reading is, in words and as a ring.
- `PolkaPieceDetails.swift`: what the library's root gives the screen for «Сведения о пьесе» of its piece (Andrei,
  2026-12-16): the title of the piece's line in the library, for the top bar (a new title engraves the
  notes again under it, `PolkaPieceSession.retitled`), the way to open the library's dialog over the screen, and what
  the library tells over the shelf (a piece that would not be deleted).
- `PolkaSpeedControl.swift`: the speed of either screen's shelf, kit rules «Скорость», R-05: `PolkaTempo` as the light shelf's «− 70 % +» (`shelf`: one width whatever it reads; under the number the beat, «♪ = 101», or while the ramp climbs `target`, «до 100 %», also in VoiceOver's value and in brass on the slider), or its number alone where the shelf gives it no more room (`ViewThatFits`, a third of the screen; − and + are in the popover then, `stepsInside`; the popover hangs on the pair, so it stays open through the change), with − and + by
  `PolkaBehavior.speedStep` (`behavior.speed-step`), held faster, and the number's popover, `size.speed-popover` wide:
  value (`typography.speed-value`) and beat, presets (`typography.preset`), slider with its ticks, the screen's
  `extra`; the notes' has «Ввести свой» (`own`) in its header and no hint (B-65), the recording's a title and a hint (`hint`, R-05); the speed is the caller's binding, and whether the popover is open too where the caller keeps it (`isOpen`:
  a shelf whose speed changes rows as the iPad turns, E-speed-4); the notes fill its `extra` with `PolkaPieceSpeed`, [polka-piece](polka-piece.md).
- `PolkaMadeAhead.swift`: views that are slow the first time in a run, made once behind the screen's paper before a touch
  asks for them (`PolkaOnceARun`: which); the notes' speed popover is (`PolkaPieceSpeedAhead`). Tests: `PolkaMadeAheadTests.swift`.
- `PolkaTempoMark.swift`: the metronome mark among words, «♩ = 72», its note in the music face at the words' size: the
  top bar, the library's card and the speed popover's heading; the mark's text itself is `TempoReading.mark`.
- `PolkaDialog.swift`: `PolkaDialogCard` (the card over the scrim, the settings' sheet's too), `PolkaDialog` (a dialog in the middle over the scrim: its title, close or a text button, content
  as high as it is, scrolling only when the room is lower, its footer; narrowed in portrait; modal for VoiceOver),
  `PolkaDialogSaved` («Сохранено» in the saving button's place), `PolkaDialogButtons` (the footer's buttons at the end over a rule), `PolkaNameDialog` (a name
  asked for: a new playlist, a selection saved, a recording's segment or mark; `initial`, `mayBeEmpty`).
- `PolkaField.swift`: `PolkaSearchField` (the library's search and the intake's list of pieces) and `View.polkaField`,
  a field's frame (`paper`, `control-border`, `ink` while typed in, `danger` when refused, at least 44 high).
- `PolkaDictation.swift`: `PolkaDictateButton` and `PolkaDictationLine`, a field's words dictated on the device
  (`Assistant/Dictation`), in «Мои наблюдения» and the assistant's field. `PolkaProMark.swift`: the small «Pro».
- `PolkaNotAdded.swift`: `PolkaNotAdded` (the files picked and those that made no piece: `Reason`, `File`; `reason`
  from a recording's failure or from the library's problem with a file, a PDF's password read here) and
  `PolkaNotAddedDialog` («Добавлены не все файлы», B-139; `words`: what happened and what to do, which the intake's
  refusal says too).
- `PolkaSoundRefusal.swift`: what a sound's file not taken is told (protected, no space, not read): the intake's
  refusal (`PolkaIntakeWords.refusal`) and the recording's notice for a sound restored alike (`notice`: two to four words, the intake's words in its (i)).

## The contract others may rely on

- No file here names a type of `PolkaLibrary`, `PolkaIntake`, `PolkaPiece` or `PolkaRecording` (the `dependencies`
  check).
- The frame holds no state; a session owns its notice, and the parts here only draw it and hand the action back.

## Tests

`tests/ipad/MotiffLabTests/PolkaPanelLayoutTests.swift` (the panel's room), `PolkaIntakeTests.swift` (the refusals'
and the files' words), `PolkaTempoMarkTests.swift` (the tempo among words), `PolkaSpeedHintTests.swift` (R-05's
hint), `tools/quality/dependencies.test.mjs` (the screens' line). The screens' UI tests walk the parts
in place: [polka-piece](polka-piece.md), [polka-recording](polka-recording.md), [polka-library](polka-library.md).
