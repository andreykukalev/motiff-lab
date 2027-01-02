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
  above the shelf, so the strip opening moves nothing; the strip is the map and, over it, what a tool needs in `PolkaFootPanel`, as high as that is), so the content's view stays through a turn. It owns the popover host, the room the panel leaves (`PolkaPiecePanelLayout`) and the rule that only the
  screen under `over` ignores the keyboard; it holds no state of the piece (`turned` tells the shape) and leaves what is on its way to `PolkaFrameMotion`. `foot` (`PolkaFrameFoot.swift`) is what stands at
  the content's foot over the strip, «Падающие ноты»: its height is taken from the content's room (`Room.foot`), its surface, coming and going are the frame's; a panel and it are never there together (`PolkaFootOrPanel`: the one opened last is seen, the other closes). With `held` (`PolkaFrameFoot.Held`) a finger has its edge: the notes are laid out once over its `lowest` and carried by `notes`, it is drawn `height` high, and let go the frame goes on from there; another `height` without a finger goes in the frame's motion. `covered`, it builds the
  content alone, where it stands. Beside it `PolkaPieceTold` (a session's notice with its way back, by the name it gives, `back`, as «Убрать такт N», else «Вернуть», or with another action the session offers, `offer`), which the notes' screen lays on the strip's line
  (`PolkaPieceLine`) and the recording's on its own (`PolkaRecordingTells`). While the panels are `away` every slot but the content stays
  laid out, unseen and untouched (`polkaAway`; what is told stands at the notes' foot then, on a band of the page (`polkaMessageOverNotes`),
  `PolkaAwayFoot`), clean paper over it; the bars are carried over the screen's edges, a page of notes (`notes`) goes up into the top bar's place and has the shelf's too (`Room.tall`), with no clean paper over it, another sheet of notes (`grows`: the whole piece, a draft, two places side by side) stays and has the shelf's, any other content stays as it is; an open panel is kept as it is and the notes have its
  room (BP-02); a content
  that is all paper (`fills`, a PDF's) takes the whole screen meanwhile, under the system's bars too (PS-14), but what `clear` leaves free at its ends (sight-reading's slider and numbers). A `plaque` (`PolkaFramePlaque`, its place and room; a take's is `PolkaTakePlaque`, [polka-piece](polka-piece.md)) stands under the top bar beside the panel, and the content's room is lower by its height while it does (`Room.lowered`), in the same motion. The frame measures the shelf's height as the shelf lays itself out (one row, or more where it folds).
- `PolkaFrameMotion.swift` (behavior.md, part 10; TL-04; #1500): the one motion of the frame's parts, `PolkaMotion.panelMove`. The frame says what is wanted (`go(to:)`, a
  `Shape`: the content's `Room`, the panel, the bars); the motion lays the content out in the new room at once under a picture of it (`Carried`), waits up to 150 ms for the page to
  tell how it came (`PolkaPageMove`), then moves all by one animation (`seen`, `way`); asked back half-way it goes back and lays out as before only at the end. `still`
  (reduced motion, another width, covered): at once. `PolkaCarriedContent` draws the picture and the live content on their way (`PolkaOnItsWay`).
  A new content that is a page gets the motion by a `PolkaCarriedNotes` of its own (`leave`, `arrive`); another change of the same page (the reflow,
  a turn, another view) goes by the same `leave`/`arrive`. The score's is `PolkaPiece/PolkaCarriedScore.swift` (`motiff.leave`/`arrive`),
  a PDF's `PolkaCarriedPdf.swift`. Test: `PolkaFrameMotionTests`.
- `PolkaStatusBar.swift`: `polkaStatusBarOnPage`, the time and the battery dark while the frame's screen is the white page in
  the dark theme (E-page-white-2), by a clear window over the app's that takes no touch (`PolkaStatusBarWindow`), there
  only meanwhile. Test: `PolkaPageTests`.
- `PolkaLibrarySound.swift`: the open piece's sound going on under the library ([polka-library](polka-library.md)); the
  sessions' side is `PolkaPiece/PolkaPieceUnderLibrary.swift` and `PolkaRecording/PolkaRecordingUnderLibrary.swift`.
- `PolkaHeldScreens.swift` (1.35): `PolkaHeldScreen`, a piece's screen that stays built out of sight, told where it `stands`
  (`PolkaPieceStand`: shown, under the library, aside) and to `sleep` (its page gives its memory back); `PolkaHeldScreens`, those there are, two
  aside kept drawn. A screen over the piece's own goes with it by `PolkaGoesWithPiece` (`PolkaLibrarySound.swift`).
- `PolkaPanelsAway.swift` (kit rules, «Скрыть панели»; brief 4.2.16; PS-13…PS-15): `PolkaPanelsAway`, the one owner of
  whether the panels are away (`hide`, `bringBack`; no mode, never kept), which the notes' tools hold
  (`PolkaPieceTools.panels`), and of what a touch of the paper does (`paperTouched`: the keyboard, then what the notes'
  screen named in `onTop`, closes before any panel goes, BP-01); `PolkaPanelsReader`, which draws a screen by it without telling its session;
  `PolkaCleanPaper`, the paper where a panel was (a `SheetTouch` hears it, a finger's touch and the stylus's); `polkaAway` (in a list not touched either, `polkaPutAway`; `slides`: the frame carries it out of sight, else it fades in the same time) and the environment's `polkaPanelsAway`. Test: `PolkaPanelsAwayTests`.
- `PolkaSessionNotice.swift`: `PolkaTold`, the notice a piece screen shows now with its wait, the one that waits for the panels (`waits`, `panels`) and what the one before it still had to say (`saidOn`; `show`, `close`),
  the one owner of both, which the notes' session holds; `PolkaSessionNotice`, a session's notice (kit, «Сообщение»): its line (`words`: `text`, then `detail`, what to do), VoiceOver's words with what only explains it (`spoken`),
  the way back and its name, the cursor and the place it takes back, or `offer`, the one action of a notice that is no
  place's (`Offer`: the phrases' Undo, a label put back, kept digits taken back; the screen's `PolkaPieceTells` does it); `PolkaPieceSession` and `PolkaRecordingSession`
  each hold one and `PolkaPieceTold` draws it. `PolkaNoticeWait`: tells it to VoiceOver and times it out
  (`PolkaNotice.shownFor`; `PolkaNoticeTests`).
- `PolkaOnLine.swift`: where a message stands on the line over the shelf: the middle, or right of what stands at its `start` («Стр. | Фразы»), before the place's
  popover while it is open (`popover`), the line's picture cleared beside it (`clears`).
- `PolkaMap.swift`: `PolkaMap`, the map of the piece over the shelf (kit «Карта пьесы», NT-07, NT-08), which knows nothing of notes: `length`, what is `shown`, the
  screen's `picture` and `cursor`, `lead` as the frame is led; 32 high at rest, 96 under the finger, up over the content; the plate over the finger; one adjustable element.
  `PolkaMapPicture.swift`: what is drawn on it once: brackets with numbers, parts, the place, bookmarks' flags, bars' numbers.
  `PolkaMapTrack.swift`: `PolkaMapTrack` (where a place lies on it) and `PolkaGrip`, the pure rule of a window taken by a finger.
- `PolkaScrollStrip.swift`, `PolkaScrollWatch.swift`: the strip at a sheet's right edge (kit «Прокрутка»), there while the sheet moves and a second after,
  or always (`stays`, a recording's), and the one owner of where the scroll view stands; `PolkaScrollThumb`, its arithmetic. Tests: `PolkaMapTests`.
- `PolkaNotesExcerpt.swift`: bars of the piece engraved on their own: `PolkaNotesExcerpt` (`request`: `notation` with
  `bars`, `staff: top` for a row's start, the key shown; `options`, the Reference's layout at its own scales; `engrave`
  in `MusicCore.run`; `page`, the HTML the view loads from `Web/` with `excerpt.css`), `PolkaNotesExcerptView` (a transparent web view that takes no touch and is hidden from
  VoiceOver, loaded again only when its page changes; live only for two places of a label in different pieces), `PolkaEngravedBars` (a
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
- `PolkaLabels.swift` (2.0 PR 8, «Метки приёмов»): the rules the screens share, pure: `PolkaLabelWords` (`nameLimit`
  40, `limited`, `sign`: two names by a dot then «+N», `day`: «14 дек.»), `PolkaLabelWalk` (the label, the order, the
  place stood at; `holds`), `PolkaLabelPair` (T-05's two places and the chosen one), `PolkaLabelArrival` (how a piece
  is opened from a label), `PolkaLabelLinks` (what the root gives a piece's screen: the catalogue, the arrival, the
  list of a label, a place of another piece).
- `PolkaLabelPicker.swift` (T-01): `PolkaLabelChip` (a name by hand; on the place, checked), `PolkaLabelPicker` (the
  popover «Метка приёма»: the place's labels, then the names last used, `offered`, at most `recentShown`; typed in its
  field, what music-core's search finds, then «Создать «…»»; Return puts or creates).
  `PolkaSessionNotice.Offer.putLabelBack`, «Метка снята» with «Вернуть». Tests: `PolkaLabelRulesTests.swift`.
- `PolkaPieceTopBar.swift`: `PolkaPieceTopBar` (NT-01, B-75): the way out (`PolkaTopBarWay`, IN-03: the books and
  «Библиотека» at the left on the notes, a PDF and a recording, the word from 760 wide; or the × at the right of what stands in the notes' place), the `pair` right after it
  (`PolkaSourcePair`; where `holdsPair` says there is no room, in a third of the screen always, it is in «Ещё»: `EnvironmentValues.polkaSourceInMore`), the title with its `composer`, which alone is cut when long (whole for VoiceOver and a pointer), in the
  middle of the whole bar or, under 1000, right after the pair (`PolkaTopBarRow`; E-pdf-21, E-toprow-3), with
  `plate`, the screen's state on a light plate («Ноты показаны»); `PolkaSightInTurn.swift` (1.35, part 11, SP-05): `PolkaSightInTurn`, in the environment as `polkaSightInTurn`: which piece of the stack comes before and after the open one at sight, the opening of it (`go`) and where it is read from (`arriving`). Tests: `PolkaSightInTurnTests`; `PolkaTitleButton.swift` (SP-01): on the piece's own screens (`way` `library`) the title with its composer is a button with an arrow, `PolkaTitleButton`, which opens what `EnvironmentValues.polkaPieceList` holds (`PolkaPieceList`, put there by the library's root: [polka-library](polka-library.md)); without it the title is words alone; `PolkaBarPlace`, the empty place of a control a screen has not; `PolkaContentsRow.swift`: a row of a list of bookmarks, the notes' and a recording's (NT-05, ZV-34); `PolkaBookmarksButton.swift`: «Закладки», its word from 1000 wide, none under 375 (PD-09) or, in a third, beside the plate (`holdsBookmarks`), and `PolkaBookmarksPlace`, its empty place on a PDF; the notes fill it in `PolkaPieceHeader` ([polka-piece](polka-piece.md)), the
  PDF and the recording in their screens. `PolkaReadOnly.swift` (NE-34): `PolkaReadOnlySign`, «Только чтение» before «Закладки» of a piece a
  later build saved; `PolkaReadOnlyHost`, on every piece's screen from the library's root, its one window (`PolkaReadOnlyWindow`), opened by
  the sign and by any change tried (`PieceEdits.readOnlyTried`; E-later-2 to 5). Nothing takes the bar's place or moves it.
- `PolkaCountBeats.swift` (IN-24, NE-10, NE-11, BP-09): the beats in the metronome's time. `PolkaCounting`, whose count it is
  (the notes' player's, a take's, none); `PolkaCountOverPlace`, the count in the middle of the shelf, over the place; `PolkaDotsUnderSign`, the dots under the metronome's
  sign; `PolkaSheetBeats`, either of them in the white capsule at the sheet's foot while the panels are away (`PolkaAwayFoot`); `PolkaBeatsPlace`, their two sizes;
  `PolkaCountBeats` the count bar by bar, the sounding beat larger and red, a note where the music comes in, where they do not fit the bar counted
  or that beat alone; `PolkaBeatDots` one dot a beat (`MetronomeDots`), closer, then the beat heard alone where there is less room. Hidden from
  VoiceOver, no animation. They observe `CountInBeats` and `MetronomeDots` ([playback](playback.md)) alone, so the shelf is not drawn again with a beat.
- `PolkaRowGrip.swift`, `PolkaGripTouch.swift`, `PolkaRowDrag.swift`: rows put in another order (the cards of «Инструменты», the stack): the grip, two lines or an `icon` of the kit, with the arrows and
  VoiceOver's actions, its touch in UIKit, which scrolls the list on at its edge (`PolkaGripScroll`), and, pure, a row on its way and how the others make room. Tests: `PolkaToolCardsTests`.
- `PolkaMore.swift`: `PolkaMoreButton` («Ещё» at a top bar's end with its popover; `panel.first-frame` marked),
  `PolkaMoreGroups` (the two groups side by side, one under the other in a narrow window), `PolkaMoreRow` and
  `PolkaMoreChoice` (its rows), `PolkaMoreHeading`, `PolkaMoreItem` (a row that closes it and opens what it names, an arrow at its end; `nodata`
  while it cannot act). The notes'
  «Ещё» itself is `PolkaPieceMore`, a PDF's `PolkaPdfMore`, the recording's is in its screen.
- `PolkaRowMenu.swift`: `PolkaRowMenu` (the «•••» of a list's row, or `quiet` at a menu's heading; on `on` while open), `PolkaMenuItems` and `PolkaMenuItem` (a short menu's rows: a sign, words, no arrow,
  a `line` between), `polkaMenuRow` for another row in it.
- `PolkaFootPanel.swift`: what a tool in hand lays over the notes' foot, the pencil's or the sections': the panel `PolkaFootPanel` and
  the place of the pencil's round sign with the steps over it (`PolkaFootSigns`). What stands in them: `Platform/Polka/PolkaFootControls.swift`
  (`PolkaFootTool`, a button with a sign over its word, `PolkaFootSign`, `PolkaFootStep`). Each stands over the map or, with the panels away, at the
  sheet's foot; `mirrored` for the left hand. They move nothing. `PolkaPieceFrame.hand` is their slot in the frame.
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
  header or, in a window, `PolkaPanelWindowBar`, which pulls it down ([polka-kit](polka-kit.md), `PolkaWindow.swift`); `left` is what the panel does as the window closes; `flush`, its content goes from side to side; `row`, the line under the header (the place's by default);
  an optional `footer` that stays under the scrolled
  content.
- `PolkaPanelsMemory.swift`: how an open piece's panels were left (IN-02, E-polka-panel-21). `PolkaPanelsMemory`: one for a piece, put
  over its screen by the library's root (`PolkaRemembersPanels`), so the notes, the PDF and the recordings share it; `PolkaPanelLeft`, one panel's: its
  scroll, what is opened out in it, what it showed last. A screen gives a panel its own by `polkaPanelLeft(_:at:)`, with the place if it is about one (one seen stands as the place changes); `@PolkaLeftOpen("name")`
  is a panel's flag kept there, in place of a `@State`; `PolkaPanelScroll`, under the content in `PolkaPiecePanelHost`, keeps the scroll and brings it back.
- `PolkaPieceSource.swift` (B-75; #1438): `PolkaPieceSource`, one of the piece's sources (PDF, photos, recording, notes alone) and the pure rule
  `all(_:document:notes:)` that works them out from music-core's `SourceLayers`; `others`, the notes a source opens that are not the main ones (#1444); those no source opens stand alone at the end;
  `SourceLayers(expected:)`, the same from the piece's summary for the first frame.
- `PolkaPieceMaterials.swift`: `PolkaPieceMaterials`, the piece's sources (`sources`, read from `sources.layers` once the screen has landed) and which of them
  is on the screen, itself or its notes (`on`, its one owner: `.notes`, `.pdf`, `.recording`, `.others`, notes that are not the main ones; `coming`, those on their way, and `onNotes`, the pair's side; `choose`, `showOriginal`, `showNotes(of:)`, `show(recording:)`, `showPdf` and `showNotes` mark `view-switch`;
  `opensPdf` and `leavesPdf` are `PolkaPdfBeside`'s, `otherNotes` (`PolkaOtherNotesOpening`) is `PolkaOtherNotes`, `opensRead` and the reading, `PolkaNotesReading`, a PDF-only piece's); `notes(of:)`, the state of a source's notes, `why`, why they
  cannot be had, `pages`, the bars its PDF's pages start with; the words of the pair and the list.
- `PolkaSourceSwitch.swift`: `PolkaSourcePair`, «PDF | Ноты» of the open source in every piece's top bar (`ml-source-pdf`, `ml-source-recording`, `ml-source-notes`; the arrow
  between them, a button of its own, `ml-sources`), `PolkaSourceNotesTab`, its second button («Ноты», «Распознать», «Ноты: 3 из 5»), `PolkaSourcePlate`.
  `PolkaSourceList.swift`: the list of sources (`ml-source-row-pdf`, `-recording`, `-notes`), from the arrow. `PolkaSourceNow.swift`:
  «Сейчас открыто», the pair's and the list's rows at the top of «Ещё» in a third of the screen (SP-06; `nowRows`), put there by `PolkaMoreButton`.
  `PolkaPdfNotesProgress.swift`: how far the reading is, in words and as a ring, a recording's and the pages' with the scan server too. `PolkaScanTrouble.swift`: why the pages sent came to nothing (B-140), in the panel of the notes and in «Материалы пьесы», and `polkaSendsScan` in the environment, which sends them again. `polkaRecordingWays` in the environment is what a recording's «Распознать» opens.
- `PolkaNotesReadings.swift`: `PolkaNotesReadings` (`materials.readings`), the notes being read of the piece's PDF and recordings, `stop(_:)`, and `closesStretch`, while the bars
  of a stretch cover the wave. `RecordingReading.swift`: `RecordingReading.shared`, the one recording or stretch with the scan server: `read(_:account:text:keep:)`, `progress`, `stop`.
- «Материалы пьесы» (B-76, B-124; #1435): `PolkaMaterialsPanel.swift`, `PolkaMaterialsPanel` over `PolkaPieceMaterials`, with a menu on each row; `PolkaMaterialCard.swift`,
  the cards of `SourceLayers` and the words of their rows (`line(of:)`, `name(of:)`, `mayRemove`); `PolkaRemovedNotes.swift`, the notes deleted, each with «Вернуть»;
  `PolkaMaterialsKeeping.swift`, the port what changes the materials stands behind (`EnvironmentValues.polkaMaterialsKeeper`: `PolkaMaterialsKeeper`,
  [polka-library](polka-library.md)). `PolkaNotesFollowed.swift`: what went into the notes with the musician's work, in words ("followed", "otherBars").
- `PolkaPieceDetails.swift`: what the library's root gives the screen for «Сведения о пьесе» of its piece (Andrei,
  2026-12-16): the title of the piece's line in the library, for the top bar (a new title engraves the
  notes again under it, `PolkaPieceSession.retitled`), the way to open the library's dialog over the screen, and what
  the library tells over the shelf (a piece that would not be deleted).
- `PolkaMadeAhead.swift`: views that are slow the first time in a run, made once behind the screen's paper before a touch
  asks for them (`PolkaOnceARun`: which); the notes' tempo window is (`PolkaPieceTempoAhead`). Tests: `PolkaMadeAheadTests.swift`.
- `PolkaTempoMark.swift`: the metronome mark among words, «♩ = 72», its note in the music face at the words' size: the
  top bar, the library's card, the shelf's tempo and its window; the mark's text itself is `TempoReading.mark`.
- `PolkaDialog.swift`: `PolkaDialogCard` (the card over the scrim, the settings' sheet's too), `PolkaDialog` (a dialog in the middle over the scrim: its title, close or a text button, content
  as high as it is, scrolling only when the room is lower, its footer; narrowed in portrait; modal for VoiceOver, which comes to the title as it
  opens and back to the button that opened it, `polkaSaysOnOpening`: a dialog whose message is said over that),
  `PolkaDialogSaved` («Сохранено» in the saving button's place), `PolkaDialogButtons` (the foot: a line, `note`, or a field, `lead`, at the start, and the buttons at the end, under it where they do not fit), `PolkaNameDialog` (a name
  asked for: a new playlist, a selection saved; `field` is the name over it, `unnamed` what stands while it is empty, `initial`, `mayBeEmpty`).
- `PolkaField.swift`: `PolkaSearchField` (the library's search, the one under a piece's title, whose `submit` opens the first piece found, and the intake's list of pieces); the fields themselves are the kit's, `PolkaFields.swift`.
- `PolkaDictation.swift`: `PolkaDictateButton` and `PolkaDictationLine`, a field's words dictated on the device
  (`Assistant/Dictation`), in «Мои наблюдения» and the assistant's field. `PolkaProMark.swift`: the small «Pro».
- `PolkaNotAdded.swift`: `PolkaNotAdded` (the files picked and those that made no piece: `Reason`, `File`; `reason`
  from a recording's failure or from the library's problem with a file, a PDF's password read here) and
  `PolkaNotAddedDialog` («Добавлены не все файлы», B-139; `words`: what happened and what to do, which the intake's
  refusal says too).
- `PolkaSoundRefusal.swift`: what a sound's file not taken is told (protected, no space, not read): the intake's
  refusal (`PolkaIntakeWords.refusal`) and the recording's notice for a sound restored alike (`notice`: what happened and what will do, one line).

## The contract others may rely on

- No file here names a type of `PolkaLibrary`, `PolkaIntake`, `PolkaPiece` or `PolkaRecording` (the `dependencies`
  check).
- The frame holds no state; a session owns its notice, and the parts here only draw it and hand the action back.

## Tests

`tests/ipad/MotiffLabTests/PolkaPanelLayoutTests.swift` (the panel's room), `PolkaIntakeTests.swift` (the refusals'
and the files' words), `PolkaTempoMarkTests.swift` (the tempo among words), `PolkaSpeedHintTests.swift` (R-05's
hint), `tools/quality/dependencies.test.mjs` (the screens' line). The screens' UI tests walk the parts
in place: [polka-piece](polka-piece.md), [polka-recording](polka-recording.md), [polka-library](polka-library.md).
