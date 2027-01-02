# Code map: iPad `Platform/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `BackgroundReading`, `ChordCard`, `ConcertCover`, `Design`, `PieceRoom`, `PieceScreen`, `PlatformMeasures`,
`PlatformWords`, `SettingsView`, `SheetLook` (`.swift`) are gone with it. What is said of them is history; the kept
files' entries stand.

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Platform`. What every folder may use; it may use none, and its known edges are baseline entries.

## Files

- `AppIdentity.swift`: the app's `name` and the piece package's `fileExtension`, read from the bundle; both are set in one place, `Config/Base.xcconfig`
  (`MOTIFF_APP_NAME`, `MOTIFF_FILE_EXTENSION`), and a text says `{app}`, which `UIText` fills in as it loads.
- `InkQueue.swift`: changes of a piece one after another, `settled` once the last has ended (the pen's, a note in words').
- `Settled.swift`: `settled`, a wait of a second at most for what another part tells a moment after it was asked.
- `DragAlong.swift` (v2.0 stage 2, Andrei 18.12; was `HoldThenDrag`): `View.onDragAlong`, one gesture whose first
  movement decides: along the view it acts, across it the scroll view scrolls; reported as `DragAlong.Phase` with its
  place (`.began` with where the finger went down). Where `takes` says so, any first movement acts. A pan recognizer on iPadOS 18 and later, which fails at once
  across and which a scroll view's pan waits for; a SwiftUI drag beside the scroll view's on 17, which tells
  `.cancelled` itself when its `@GestureState` is put back with no end told (SwiftUI calls no `onEnded` then).
- `TouchesBegan.swift` (v2.0 «Лист на пюпитре»): `TouchesBegan`, every touch that begins in the view's window told with
  its place and type and never taken (a recognizer on the window that fails as the touch begins), for what closes by a touch
  beside it while that touch still acts, for the wave of a recording ([polka-recording](polka-recording.md)) and for a
  bar's buttons, which ask whether it is a finger's (`PolkaPress`).
- `Connection.swift` (v1.8 с-1): `Connection.isOffline`, the one rule for «no connection on this iPad» of the sign-in
  (`AccessToken`) and the scan server (`ScanServer`); a file provider's own reachability stays `LinkProblem.isOffline`.
- `AccessToken.swift` (v1.8 с-1): what asking MSAL for a token without the player came to (token, signed out, sign in
  again, offline, unavailable), read by `Account` and, as `ScanProblem(token:)`, by Import.
- Ports. `MusicCore.swift`: `MusicCore.call(piece:, name, json)`, `run` (the core's thread, one call after another),
  `facadeRequest`, `facadeObject`; `FacadeAnswer.decode` (B5) reads an answer once into its type (a missing field is
  logged, asserts in Debug, shows `.problem`), `FacadeAnswer.message` music-core's words. `PieceCore.swift`: the one way
  to a call by name (0031 step 1b), the typed calls answering `PieceCore.Answer` (v1.16: `path`, `keepPathStep`, answered
  as `PathAnswer.swift`, the path memory's places as the work trace reads them (each with its doors, its time and its bars); 2.0 stage 3: `chords`, `playback.chords`, answered as `ChordRoundAnswer.swift` (the bars of a stretch with the chord each sounds in «Аккорды по кругу»; `span`, the request's stretch); 1.38: `playNow`, `playback.now`, answered as `PlayNowAnswer.swift` («Сыграть сразу»: the place, its chords, basses and the melody's beginning; `PlayNowSound`, what `playback` is asked of it), and beside it `StructureCalls` with its answers and `ownReading`'s in `StructureAnswer.swift` («Как устроена»: what the notes state, the new bars, the sections of the app's version and of the musician's), and `HarmonyCalls` with its answers in `OwnChordAnswer.swift` (a place's keys, `structure.key`; the sheet of a chord, `ownReading.chord`); v2.0, decision record 0042: `recordingWork`, `addRecordingSegment`, `restoreRecordingSegment`, `changeRecordingSegment`, `removeRecordingSegment`, `setRecordingSound`, the `recording.*` calls on a recording of the piece by its original's id, each answering `RecordingWorkAnswer.swift`: the recording's length, its saved segments and marks in time order, its sound and the sound's limits, and after a removal the entry removed, which the restore sends back); `PieceCoreCalls.swift`: the calls not
  typed yet (`PieceCore.Call`, `PieceCore.NoPiece` by raw value); a helper takes a case, never a name. `ScorePage.swift`
  (`PageCommand`, `PageEvent`, `pageScript`), `DrawnPlaces.swift` (`HeadGrip`, `LabelSpot`, `DrawnPlaces` (what the page last reported of where it drew: the playheads' handles, `grips`, followed by VoiceOver's cursor, and how many times it laid the bars out, `layouts`, followed by VoiceOver's bars)) and `RollPage.swift` (`RollCommand`, `RollPage`, `RollPosition`, `RollZoomStep`) with `RollEvent.swift` (`RollEvent` with the roll's
  values; a message the page never sends goes to `RollEvent.broken`, a hook apart from
  `FacadeAnswer.broken`): the one port to each page (0031 steps 2, 12).
- `NoteNaming.swift`: `NoteNaming` («Как называть ноты»: letters or syllables, over `DeviceSettings`; `kept` before the settings
  are read, `changes`).
- `RecordingReads.swift`: `RecordingRead`, a stretch of a recording as the scan server heard it with the musician's own chords, and `RecordingReads`, where they are kept
  on this iPad only (`RecordingReads/<environment>/<piece>/<recording>.json`, gone with the piece); `RecordingBarsAnswer.swift`: `recording.bars`, their bars.
- Typed answers, naming no feature type: `RecordingFrameAnswer.swift` (`RecordingFrameAnswer`: `frame` with its "offered" and "signatures"; `RecordingFrameWritten`: `sources.notes.frame`; v1.8 з-6), `PieceAnswers.swift` (`SelectionAnswer`,
  `PlaybackAnswer`,
  `RhythmCountAnswer`, `RhythmHandsAnswer` and `RhythmPlaceAnswer` (`RhythmAnswers.swift`, 2.0 stage 3: `rhythm.count`, `rhythm.hands`, `rhythm.place`), `RollAnswer`, `SourceLayersAnswer`, `CorrectionsAnswer`, `EditsLayerAnswer`, `PerformanceAnswer`, `PerformancesAnswer`,
  `VersionHead`), `LinesAnswer.swift` (`LinesAnswer`, `LinesNumbersAnswer`, [the lines](workspace-lines.md)), `PhraseAnswers.swift` (the musician's own phrases and two places side by side:
  `PhrasesAnswer`, `PhraseState`, `PhraseNeighbourAnswer`, `PlacesCompareAnswer`), `ComparePage.swift` (what the app calls on `Web/compare.html` and hears from it), `CompareEngraver.swift` (two places engraved on one line for the page's width, over `DraftEngraver`), `GuitarAnswer.swift` (`GuitarViewAnswer`, `guitar.view`, v1.9 и-1),
  `GuitarChoice.swift` (the piece's «Инструмент» choice kept on the device, `motiff.guitar.<id>`, its Pro part, and
  `GuitarPlay`, what of it sounds), `DraftAnswers.swift` (the drafts' answers), `IdeasAnswer.swift` (`ideas`, `idea.keep`, v1.6 i-18), `FormSection.swift` (Piece DNA's lane, the Contents, the
  letters), `CheckPageEntry.swift` (a scan's page as `check` counts it, v1.6 i-8), `VersionEntry.swift` (a version as
  `performances` lists it).
- The piece. `OpenPiece.swift`: a piece opened in music-core, engraved, a PDF piece (`isDocument`), a recording only
  (`recording`), a draft shown (`draft`); `readablePdf`, the one test of a PDF this iPad can show; `title(of:given:own:)`,
  the one title a piece opens with (a new file's music-core's, its name cleaned; a project file's own name, v1.13);
  `starter`, a piece the app carries opened with its title, composer and tag set (`project.metadata` on the open piece,
  v1.17). `StarterPieces.swift` (v1.17): `StarterPiece` and `StarterPieces`, the list the app carries
  (`src/shared/Playback/Starter/StarterLibrary.json`, Für Elise first; `others`, `details`). `ProjectFiles.swift`:
  `ProjectFileCache`, the projects' folder, `save` (through `PieceFileKeeper`), `saveNew`, `newURL(for:)` (the one naming of a new project file, by
  the work's title, `fileName(for:)` safe, numbered when taken), `PieceSummary` (`isCopy(of:bytes:)`, a piece the app carries as it gave it, v1.17; since v1.13 its `marks`, `drafts` with `read(_:drafts:)`'s `project.drafts`, and
  `opened`; 2.0 PR 7 its `labels`, `[PlaceLabelEntry]`). `PieceFileKeeper.swift` (2.0, build 1.25): `PieceFileKeeper`, the one writer of the open pieces' files: `keep`
  (the screens' sessions: from here on every change of the piece goes to its file), `edited`, `save` (one write of a file
  at a time, those asked for meanwhile one more), `settled` (every change so far is on the disk, for the app being left and for another piece taking the screen,
  `ClosedPieces.close`, which then forgets the piece here, `closed`; `isOwn`, whether the file is still what the piece was read from or wrote,
  by `FileStamp.swift`'s inode, size and date; the screens are asked for theirs first, `PieceWorkKeeping`), `rest` and `goOn` (the same for the piece to open again from its file: its
  screens end what the hand is at and take no more work, #1496),
  `discard` and `takeBack` (an open piece being deleted: nothing writes its file); `PieceEdits`, which counts the changes
  as `MusicCore.call` gets their answers and tells the keeper (`calls`, the calls that change what the file keeps; `isWorked`, whether
  any but where the musician is was among them),
  and tells of a change refused or not begun because the piece is a later build's (`readOnlyTried`, `OpenPiece.triesChange`), for its window
  (`PolkaReadOnlyHost`, [polka-shared](polka-shared.md)).
  `LabelFiles.swift` (2.0 PR 7, decision record 0044):
  `PlaceLabelEntry`, a label as music-core answers it; `LabelFiles.apply(_:to:open:language:write:)`, a label renamed or
  deleted in every piece file as one step (music-core's `library.labels.edit` changes them all, the files are written
  by `PieceDetailsFile.write`, and a failed write puts the written ones back; the piece on the screen takes
  `labels.edit` and the app's save), and `undo(_:open:language:write:)` with the `Step` it returned (its `restoring`
  is the redo). No screen calls it yet (PR 8). `EarlierCopies.swift` (Andrei's answers of 22.12 and 25.12): each project file an earlier build wrote
  (by the version in the file's head) copied once, before this build can save it, to the projects folder's "Before 2.0"
  (version 24 or earlier), "Before 1.28" (25 or 26) or "Before 1.32" (27), a `Step` for each (`keepAll(in:)`, called by
  `LibraryModel.reload` and `CloudSync.run`; `keep`, `step(of:)`); a copy there is never written again. `SoundStamp.swift`: a sound's
  file by its size and date and the name of what is kept of it in Caches (`RecordingLevelsCache`, `RecordingNotesStore`). `OriginalSounds.swift`: a recording's
  sound kept beside the project file, a recording picked read once (`Picked.addition`, its fields of
  `sources.original.add`), `add` (the one way a recording becomes an original whose sound this iPad keeps, for
  Sources, the intake and the walk's seed: added, its sound kept, taken out again when the sound could not be), and `request`, the one request of the calls that see the sources as this iPad has them; `kept`, this environment's folder of a kind of sound kept on the device. `TakesStore.swift` (2.0 stage 3, brief 4.9.6): `Take` and the musician's takes kept on this iPad only, `Takes/<environment>/<piece>/index.json` with each take's `<id>.m4a`; while a take is recorded `<id>.pcm` and `<id>.json` (`begin`, `finish`), so that one cut off is there as the piece is opened again (`tidy`, which also joins the takes over the PDF and drops the sounds of deleted ones); `add`, `remove` and `putBack`, `removeAll` (with a deleted piece, `LibraryModel.delete`), all over `TakesDesk`, off the main thread, one after another; `TakeSound.swift`: the samples as they are recorded and the m4a made of them; never in the project file, never sent. Test: `TakesStoreTests`. `ScanReview.swift`: a scan's Check bars kept on
  this iPad (`ScanReviewStore`), `ScanVariant`. `ChordCard.swift` (the Assistant links): `ChordCardRequest` and the environment's `chordCard`, the one chord card the Workspace gives (Reference's `ChordGlance`) to the answers that name a chord. `ReferenceStart.swift`: where the Reference opens when an answer opens it. `KeyArc.swift` (v1.19): a note's move on the keys, from one key to the one it went to, the map's move card's keys (`HarmonyScheme.Keys`) drawn by the Reference's `MiniKeyboard` marks. `BackgroundReading.swift`: the library's recognition as a piece's
  screens see it (built by `Workspace/PieceScreen` from `Import/RecognitionQueue`). `EngineKeeper` (`stands`: paused, and nothing starts it, while its piece is aside; every sound's
  pauses; under the app's own tests, `silent`, nothing reaches the speakers), `Engraver` (the A4
  page's options `a4`; `Notation`, what music-core wrote of a piece for it).
- `PieceLines.swift` (1.28, decision record 0047): a piece's notes on its own lines, whichever way the iPad is held.
  `LinesAnswer` (`lines`, `lines.set`; `PieceCore.linesHere`, `setLinesHere` on the core's thread); `PieceSheet`, the page
  they are laid out on, made for the iPad upright: 1900 of Verovio's units wide (Für Elise's 19 lines), 2100 for the lines
  of before 1.28 («Как сейчас»), for a PDF's lines the width at which the notes are as large a part of the page as on
  paper; `holding`, the sheet lines that run over the foot fit on (closer first, then every page higher);
  `PieceLayout.engrave`, which `Engraver.engrave` calls with no options: lines not kept yet are laid out by Verovio, those
  of «Обычно» with even bars, and written into the piece, the kept ones are laid out as they are (`breaks: encoded`), in
  another key and with dense bars too. Test: `PieceLinesTests`.
- `LabelMoved.swift` (#1434): `LabelMoved`, a place led on the page, and `LabelSign`.
- `LabelAnswers.swift` (2.0 PR 8): music-core's answers about the labels, typed, no words: `PieceLabelsAnswer`
  (`labels`, `labels.edit`, `project.labels`: the labelled places with their bars, the phrase's name, the labels in
  order, `draft`; `place(at:)`, `names(at:)` by exact span; `read(_:of:)` with the `state` and `previous`),
  `LabelledPiece` (what the catalogue is worked out from), `LabelsAnswer`, `LabelSearchAnswer`, `LabelPlaceRef`,
  `LabelPlacesAnswer`, `LabelNextAnswer`, `LabelOrder` (by pieces or by date). `PieceCoreCalls.swift` names the calls
  (`labels`, `labelsEdit`; without a piece `libraryLabels`, `.search`, `.places`, `.next`, `projectLabels`).
  `ScorePage.swift`: the command `labelMarks` and the event `labelMark(place, at: sign)`.
- `LibraryFile.swift`: one of the library's own files beside the project files, read as text, changed by a music-core call
  and written only over the text that call was given (`change`, tried again over a file written meanwhile), never over
  one that cannot be read. `ObservationsRecord.swift` (`Observations.json`, docs/observations-file.md: read, add, edit,
  delete, restore; `OwnObservation`), `LabelWordsRecord.swift` (`Labels.json`, docs/labels-file.md: the labels' words, `keep`,
  `edit`, `undo`) and the playlists' record below use it.
- Packages of pieces (0051, docs/package-file.md, "The calls"). `PackageCore.swift`: `PackageCore.call`, music-core's `package.*` calls, each on a
  thread of its own with its progress (`PackageProgress`) and stopped by cancelling the task; `PackageAnswers.swift`: what
  they answer (`PackageContents`, `PackageReady`, `PackageUnmarked`) and why not (`PackageFailure`).
- The library's playlists file (v1.7 p-4). `PlaylistsRecord.swift`: `PlaylistsRecord.of(folder)`, one per folder,
  `Playlists.json` beside the project files; its one writer (main actor): `move` (the pieces' old `metadata.playlists`,
  each piece once, by `.Playlists-moved.json` beside it: the library's reading, a copy the sync fetched, «Получить
  здесь», a file opened from Files), `edit` (a `playlists.*` call, written only while the file is still the one it
  gave, else done again; none while the file cannot be read), `put` (a folder import's folders, a split's collection;
  false when the file could not take them); the sync's `PlaylistsFileStore` (`current`, `replace`, never over a file
  that cannot be read) and `PlaylistsCopy` (moved here from `Account/PlaylistsSync`); `ShelfPlaylist`, `PlaylistsEdit`.
  `SharedStack.swift` (0054): the stack as it goes between the iPads, as `stack.resolve` takes and answers it, and the sync's
  `SharedStackStore`.
  `PieceCore.answer` (`PieceCoreCalls.swift`): a piece-0 call with JSON fields, nil on an error (was `CloudSync.core`).
- Language and errors (v2.0 stage 0, `docs/v20-kept-layer.md`). `AppLanguage.swift`: the interface's language, the one
  owner of the choice (`motiff.language`; `chosen(in:preferred:)`, `current`, `all`); `UIText` reads its words in it.
  `ProjectError` (`ProjectFiles.swift`) and `EngraveError` (`Engraver.swift`, with the language a piece was opened in)
  tell a `Reason`, music-core's words or a case; `OnlineFailure.swift`, why a project saved online did not come. Their
  words, the old interface's, are `PlatformWords.swift` (`message`, `OnlineFailure.key`, `FacadeAnswer.problem`), which
  goes with `UIText`. `BarBeat.swift`: a position as bar and beat, with the part of the beat before it (`BeatPart.swift`:
  «4.2½»). `BarSpan.swift`: a stretch's address, the one way the app writes and says one (kit «Такты числами», 22.12;
  edges inside a bar, 23.12): on the screen numerals, the same in every language (`BarBeat.text` «6.2», `BarSpan.text`
  «8.», «5–8», «0.3–4.2», «4.3–8», `barsSpan` for whole bars, `barsList` «1., 3., 5–8»); for VoiceOver words
  (`BarBeat.words` «такт 7, доля 2», `BarSpan.words` «такты 9–12», «с затакта по такт 4, долю 2», `afterWords` «такта 4, доли 2» after «после»). The address of a stretch
  of time, and the time of an address, are `BarBeats`' (Playback). The page's copy of `BarSpan` is `Scripts/score/bar-numerals.ts`; `tests/shared/glossary.test.mjs` lists every text that says a
  bar's number in words, each VoiceOver's.
  `PageTurnKey(typing:)` takes the interface's measures; the old interface's are
  `PlatformMeasures.swift` (`Room.docked`, set by `MotiffLabApp`) and `TypingFocus.swift` (`PageTurnKey()`).
- `KeySafe.swift` (2026-12-26): where one secret of the musician is kept; `KeychainItem`, in the iPad's keychain, never on
  another device. Used by `Assistant/AssistantModelChoice`.
- `ConversationFiles.swift` (v2.0 A2): where a piece's conversations with the assistant are kept on this iPad, and that
  they go with it (`removeAll`), read and written on its one `queue`; what is in a file is `Assistant/AssistantStore`'s.
- Settings and words. `DeviceSettings.swift` (v1.6 i-14, out of `Account/SettingsView.swift`): the player's settings on
  this iPad, music-core's `settings.state` from the values kept in `motiff.settings`, each change after the one before
  (`queueChange`, E-settings-1); `resolved(overrides:)` lays a piece's own over them; read by the score, the roll, the
  assistant, scans, Piece DNA, the Reference and the app's appearance; shown by `Workspace/SettingsSheet`. With it
  `PageControlsShown.forget`, run once on launch: the two kept switches of «Управление на листе» go (v1.7 e-1).
  `PageViewSettings.swift` (v1.7 e-3): «Вид страницы» kept on this iPad (`motiff.pageView.*`), its one owner
  `PageViewModel.shared`, which also holds concert mode for the piece open, never kept (brief 4.2.11; its cover over the pages is the piece screen's `PolkaSightReading`); `PageTurnInput.swift` (e-4): the keys and gestures that turn both views' pages
  ([`workspace-paging.md`](workspace-paging.md)); `SheetTouch.swift` (E-touch-1): `SheetTouch`, a finger's touch of the notes, a PDF or
  clean paper or a list told from a flick, a hold and a lead by its slip, speed and time (`FingerWay`), the sheet it led (`LedSheet`) brought back; it recognises nothing
  and stops no gesture; `PieceLines.swift`, `PieceSheet.swift`, `BarWidths.swift`, `EngravedStaff.swift`: a piece
  laid out on its own lines ([`workspace-lines.md`](workspace-lines.md)); `ScreenDensity.swift`: the
  screen's points to a millimetre, by its pixels (E-polka-panel-7); `PieceRoom.swift`: the
  room between the strips (`frame`, written by `Strips`) and `picture`, what it shows, for «Продолжить» (spec
  library-on-call §3). `UIText.swift`:
  the shared words, then each folder's `<Folder>/Words/<Folder>.<language>.json`, merged (which key goes where:
  `tests/shared/i18n.test.mjs`); `UIText.current` in the language picked (`motiff.language`), else the iPad's; `noScanServer` (v1.13, the
  words with no scan server, said by Import, Sources and Check).
  `InterfaceLanguage.swift`: a new choice saves the open piece, rebuilds the app under `.id(language)` and opens it again
  (a screen hands its piece over by `handsOver`, `Workspace/PieceScreen.swift`).
- Look and input. `Design.swift` reads `design/kit/tokens.css`. Kit views more than one folder uses: `FlowLayout`
  (rows that wrap, centred or topped, `alignment`; Marks' `FlowRow` merged into it, v1.6 i-16), `SegmentedChoice` (ds.css `.seg`, v1.6 i-13), `PageStepper` (− a number +, held to step on; a page, a place's bars, «Ноты крупнее»'s percent; from `Pdf/` in v1.7 e-6), `MoreItem` (a row of More, icon and word, on the notes, the PDF and the recording, v1.11), `CheckedMenuRow` (a row that shows its choice: the mode's menu, the switch of views', the draft sheet's; v1.11), `ItemReach` (`itemReach`, a strip's fingertip, and `stripPopover`, a popover under a strip's item that leaves it behind; v1.11; open, it says so, v1.17), `PopoverShield` (`OpenPopovers` gathered by `OpenPopoversKey` from `stripPopover`, and the shield `Strips` lays over the room while one is open: a touch there only closes it, E-popover-1, v1.17), `FieldLook` (ds.css `.field`, the
  one-line fields of Library, Pdf and Account, v1.6 i-14), `CheckBox` (ds.css `.check`, the one tick box of Library and
  Import; v1.7 p-4 review 1, out of `Import/FolderFoundSheet` with Library's `TickBox` merged into it). `WritingHand.swift` (the hand chosen in «Настройки», «Рука»). `HighlightInk.swift` (a highlight's four inks; their colours in `PlatformMeasures.swift`),
  `Recolouring.swift` (a change of the highlights by value, kept in the Pen's history). `TypingFocus.swift` (`Typing`,
  `TypingShield`: a tap outside a field hides the keyboard). `SheetLook.swift` (v1.12, out of `Import/AddPiece`):
  `SheetCloseButton`, a sheet's ✕, and `fittedSheet()`, a sheet as tall as what it holds. `BundleSchemeHandler` (the
  app's files to the web views, counted for the probe's `served=`), `WebContentWatch` (a page loaded again when its
  process ends, unless its controller emptied it, `rests`; its load's steps are the switch's phases `nav`, `commit`, `loaded`, `lost`, the roll's with `roll` before
  them), `ViewStates`, `BackgroundTime`.
- `PolkaSpeed.swift`: the `os_signpost` intervals the screens of «Полка» and the kept score mark
  (`docs/performance-baseline.md` «2.0 stage 1»; subsystem `lab.motiff`, category `speed`): `tap`, `page-turn`,
  `play.sound`, `panel.first-frame` (a panel, «Ещё» and «Что делает касание»), `speed-popover.first-frame` (the speed's popover), `rotation.blank-frame`,
  `library.first-frame`, `library-search`, and `open-piece`, begun by the library's `open` (`beginOpening`) and ended by
  `PolkaPieceSession.pagesMoved` when the first page is engraved (`endOpening`), or by `PolkaRecordingSession.open` when
  a recording's Play can answer; stage 2's `zoom` (a step of the recording's wave) and `view-switch` (the notes and a
  recording of the piece changing places: `beginOpening` takes the name of the interval it begins), `whole-piece.picture` («Вся пьеса» shown to its picture), and `intake-choice`
  and `video.first-wave` of a recording that comes from outside ([polka-intake](polka-intake.md)). It names no screen,
  so every folder may mark them; `SpeedUITests` measures each through `XCTOSSignpostMetric`.
- `Polka/`: version 2.0's kit «Полка», its generated tokens and icons and its SwiftUI components, mapped in
  [`polka-kit.md`](polka-kit.md).
- `MotiffLabApp.swift` (the app, its settings and account in the environment; in Debug, `-ml-polka-gallery` opens the kit's
  gallery in its place); `ScreensHook.swift` (the Debug probe
  `ScreensProbe`, under `-ml-screens`: the score's screen, the PDF's, and the recording's as its session says it
  through `ScreensProbe.recording`, a closure, so Platform names no type above it, and the notes' sound, the one
  cursor, «Повтор» and the transport (`tick=`, `loop=`, `playing=`), through `ScreensProbe.sound`, the same way;
  `over=` and `first=`: the view controllers UIKit presents over the app's windows and the view with the keyboard); `ProbeCounts.swift` (what the probe counts, kept code too: the switch's phases,
  the main thread's longest stall `stall=`, the files served `served=`; out of `ScreensHook` in v2.0 stage 0);
  `ScreensServer.swift` (Debug, `-ml-screens-server`: the Motiff Lab API pretended for the UI walk, given to `Account` as its session).

## The contract others may rely on

- Every facade name sent is in `tests/contracts/facade-calls.json`; only the port's two files call `MusicCore.call`,
  each enum case named after its call (`facade-calls-contract.test.mjs`).
- The typed answers decode `tests/contracts/facade-answers/*.json` (`FacadeAnswerFixturesTests`, the phrases' in `PhraseAnswerFixturesTests`, the rhythm's in `RhythmAnswerFixturesTests`, each a `FacadeFixturesCase`), kept equal to the
  facade's answers by `FacadeAnswersContractTests`.
- `PageCommand`, `PageEvent` are `tests/contracts/score-page.json` (`score-page-contract.test.mjs`,
  `ScorePageContractTests`); `RollCommand`, `RollEvent` are `roll-page.json` (`roll-page-contract.test.mjs`,
  `RollPageContractTests`); `DraftCommand`, `DraftEvent` are `draft-page.json` ([polka-draft](polka-draft.md)); no other file builds a roll's or a draft's call.
- Every `language:` sent to music-core or the assistant is `text.language`.
- music-core's calls run in the order `MusicCore.run` is reached: an async helper around it that would hop off the
  caller's actor first takes `isolation: isolated (any Actor)? = #isolation` (as `PieceCore`
  does) where its calls must keep their order with the caller's others. A work never waits for another call.
- An open piece's file has one writer, `PieceFileKeeper`; a call that changes the piece is in `PieceEdits.calls`, or
  among the calls known not to be written after them in `tests/shared/facade-calls-contract.test.mjs`.

## The state it owns

The interface's language (`motiff.language`) and the device's settings (`motiff.settings`, `DeviceSettings.shared`,
written only by its `set`, `apply(preset:)` and `update`). The rest: not recorded yet.
- `TypedTempo.swift`: a tempo as a field takes it (digits, three at most; nil when empty or 0), for the recording's
  frame (`FrameEntry.tempo(typed:)`).

## Baseline entries that protect it

UX baseline: `SET-01` (`DeviceSettings`), `SCAN-02` (the engine's choice). Quality ratchet: 23 folder edges known when the check came or moved here
with their code (`MotiffLabApp`, `OpenPiece`, `ProjectFiles`, `ScreensHook`, `ViewStates`, `InterfaceLanguage`, …).
