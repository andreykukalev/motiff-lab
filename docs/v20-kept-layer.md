# v2.0 «Полка»: the kept layer

Status: done, 2026-12-15 (stage 0 done, parts 1 to 4: storage, library, cloud sync; playback, platform; scan, import,
assistant; piece and workspace; stage 1's cutover done: the `UI` files and the words adapters deleted, every `SPLIT AT THE
CUTOVER` plan carried out, «Полка» is the app; see «Stage 1: what remains»). Replaces nothing. Follows ADR 0041 (PR #997).

## Stage 1: what remains

The cutover (branch `claude/v20-s1-cutover`) deleted every file listed `UI` below, the words adapters
(`*Words.swift`, `PlatformMeasures.swift`, `TypingFocus`'s old measures), the old kit (`design/kit`, `DesignTokens`,
`Color.ds`, `dsType`, `DSButtonStyle`, `Icon`, `Icons.xcassets`, `tools/icons`), the old score page (`Web/score.html`
and `score.css`; the kit's page took their names) and every text key no Swift file reads. The app's root is
`PolkaLibraryRoot` (`Workspace/MotiffLabApp.swift`), with no switch; the Debug gallery (`-ml-polka-gallery`) stays.
Where a kept type needed a word the deleted adapters gave, the word moved into the kept type itself, by its code:
`ScanProblem.text(_:)`, `AwayReason.text(_:)`, `EngraveError.message`, `ProjectError.message`; nothing else was
re-homed. What is kept and not yet shown by a 2.0 screen, waiting for its stage:

- Kept models and controllers with no screen yet, which still word what they tell through `UIText` (the one text
  mechanism): `SourcesController`, `OriginalsController`, `MarkedReading`, `Recording`, `PhotoReading`, `PieceSplitter`,
  `RecognitionQueue`, `FolderImport`, `AssistantController`, `RollController`, `InsightsController` and their parts.
- The guitar's data (`Instrument.guitar`, `GuitarAnswer`, `GuitarChoice`, `audio/guitar`): ADR 0041 decision 5 drops
  the guitar's interface; its sound and music-core's answers stay until a decision on them.
- `InputRules.Gestures.modes`, the old gesture table, which `StylusTests` and `ScoreController`'s default still use;
  the 2.0 piece screen uses `.kit`.
- Protocols left with no conformer once their adapters went: `RecognitionWords` (`RecognitionQueue.words` is nil) and
  `FocusCardWords`.
- Gone since (stage 2's close-out, decision 4 of its brief): the old recording player of `Sources/` (AVAudioPlayer,
  the «Исполнение» capsule's sound). A recording is heard by `Playback/RecordingPlayer`; `SourcesController` lost the
  capsule's hand-over (`performance`, `handOver`, `takeHanded`, `leave`, `switchReturned`, `handedAway`, `putAway`)
  with `SourcesHandover`'s recording and `ClosedPieces.isClosed`; a draft's «Как на записи»
  (`ScoreDraftPlaces.hearTechnique`) plays its stretch once through a `RecordingPlayer` of its own (`playOnce`).
- In `src/shared`: the page contract's old menu and guitar messages, and the old palette in `theme.ts` and the roll's,
  which the kit's page and the roll still read until their stages give them the kit's look.


Version 2.0 replaces the whole iPad interface. Stage 1 deletes every old interface file in one switch and builds the new
screens; only code with no interface survives. Stage 0 makes that code independent of the old interface first, with no
visible change. This file is the list stage 1 works from: every file of the app is `KEEP`, `SPLIT AT THE CUTOVER`
(with its plan below) or `UI`.

## Rules for kept code

A kept file (`KEEP`) names no `UIText` (the old `Words/*.json`), no old design token (`DesignTokens`, `Color.ds`,
`CGFloat.ds`, `dsType`, `DSButtonStyle`, `Icon`), no SwiftUI view, and holds no presentation state (which panel, sheet,
toast, menu or tab is open). What it has to tell the player it tells as a typed code (an enum, with associated values
where needed); the interface words it. The interface's language is `Platform/AppLanguage`, music-core's words
(`FacadeAnswer.message`, a refusal's "message") and the system's (`localizedDescription`) are data, not interface text.

The old interface reads the codes through words adapters, files named `<Folder>Words.swift` (`PlatformWords`,
`AccountWords`, `LibraryWords`, `PlaybackWords`, `ImportWords`, `MarksWords`, `InsightsWords`, `WorkspaceWords`; the
old kit's colours and measures in `PlatformMeasures.swift`): they give the old API by its old names (`message`, `problem`, `playlistsNote`,
`line(_:)`, `key`, `LibraryModel(text:)`), so every string the player sees and every test stays as it was. They are
interface files: they go at the cutover with `UIText`, and no kept file reads them. Tests that call an adapter (the
baseline's included) are rewritten with the interface they test.

Where a kept type needs the interface's words or measures to do its work, the interface hands them in, and the old
interface's adapter keeps the old call: words by a protocol the kept type names (`FocusCardWords`, which `UIText`
conforms to, and `FocusModel(selection:)`), a value told back by a callback the interface sets (`TempoSetting.stepped`,
said by the score's workspace), a measure as a parameter or a value set once as the app starts (`ScreenPage.room`,
`PageTurnGestures.attach(to:swipes:edgeZone:)`, `PageTurnKey(typing:)`; the old ones in `PlatformMeasures.swift` and
`TypingFocus.swift`). The scan batch's stored reasons are worded by `RecognitionWords`, handed in as
`RecognitionQueue.words` with the account (`UIText` conforms in `ImportWords.swift`).

The folders stay as they are: the `dependencies` check's folder table (`IPAD_FOLDER_USES`) is unchanged, a file split
keeps its kept part under its name and moves its views to a new file beside it (`OnlineShelf`, `EnvironmentPanel`,
`TestLibraryPanel`, `AwayPieceSheet`, `MetronomePill`, `TempoControl`, `PositionTransportView`, `ScanPanels`,
`ScanProgressBar`, `UnreadPagesRetry`, `DocumentCamera`, `PhotoReviewScreen`, `PhotoReadingPanel`, `AnswerLinkViews`,
`AssistantDraftCard`, `DictationButton` and part 4's, listed under «Done»), and a folder edge that moved with its code moved its baseline entry.

## Done

- Storage and Platform: `AppLanguage` (the language choice, `UIText` reads it), `ProjectError` and `EngraveError` with a
  `Reason` (`ProjectFiles`, `OpenPiece`, `Engraver`, `StarterPieces` take the language and the starter tag's word).
- Library: `LibraryModel` (`language`, `failure: LibraryProblem`, `playlistsNotice`, `openStarter(_:tag:)`),
  `LibraryShelf`, `LibraryPlaylists`, `AwayPieces` without words or views.
- Cloud sync and account: `LibrarySync` (Workspace) owns the passes, what they found, Get it here and Delete here and
  online, which lived in the library's view (`LibraryOnline`); `Account` (`signInFailure`, `ProfileNotSaved`),
  `SyncConflict.Kind`, `TestLibrary.Refusal`, `OnlineFailure`; `Environments`, `OnlineProjects`, `TestLibrary` without views.
- Playback: `Player` (`soundFailed`), `TempoSetting` (`stepped`, a `TempoRamp.Step`), `TempoReading`, `TempoRamp`,
  `Metronome`, `FocusModel` (`place`, `FocusCardWords`), `BarBeats`, `PlaybackScope` without words or views; their words
  `PlaybackWords`, their views `MetronomePill`, `TempoControl`, `PositionTransportView`.
- Platform: `BarBeat` out of `UIText`, `ProbeCounts` (which kept code counts with) out of `ScreensHook`;
  `FacadeAnswer.problem`'s words in `PlatformWords`; `InterfaceLanguage` without its view modifier (`handsOver`, now
  `Workspace/PieceScreen`); `ScreenPage` and `PageTurnInput` without old tokens or `Typing`. `src/ipad/Internal/YouTubeAudio.swift` tells a typed `Failure` (`sound`); `InternalWords.swift` keeps
  `piece(_:text:)` as an adapter.
- Scan and import: `ScanProblem` is typed (`engineMissing`, `unreadableAnswer`, `unreadablePdf`, `noneRead`,
  `notJoined`, `noJobs`, `marksNotRead`, `fileMissing`, `onPage`; a server's or music-core's words stay `server`);
  `ScanServer`, `ScanParts`, `ScanJobs` (`jobPlan`), `ScanMarkedPages` (`Plan.here`), `ScanPageAgain` (`Outcome.why`,
  `read(language:)`), `VectorPages`, `RecognitionQueue` (`words`, `AppLanguage`), `ImportJob`, `RecordingPiece`
  (`Failure`, `make(_:language:)`), `PhotoPiece` (`Failure`, `make(image:language:)`), `PhotoImages`, `PhotoPages`,
  `PhotoReadings` without words or views; their words `ImportWords`, which keeps every old call
  (`ScanProblem.text`, `onPage(_:_:)`, `read(…text:)`, `make(…text:)`, `jobPlanLine`, `hereLine`, the progress lines).
  `YouTubeAudio.piece(_:language:)` tells a typed `PieceFailure`, which `InternalWords.swift` words.
- Assistant: `AnswerLinks` (`AnswerText` parses, `AnswerLinkViews` draws), `AssistantDraftOffer` (its words in
  `AssistantDraftCard`), `Dictation` without words or views.
- Piece and workspace (part 4): views out of their models' files into files of their own (`AssistantPracticeChip`,
  `CircleDrawing`, `PdfNotesSwitch`, `NotesPictureView`, `MarkerPopover`, `RollPickSwitch`, `RecordingWaveView`,
  `FrameChoiceViews`, `ReferenceNotationView`, `AboutPanel` with `TestingSection`, `ProTag`, `EditsLayerSection`,
  `ReadingMarksViews`, `MarksViews`, `CheckDrawer`); the words left in the models to `MarksWords` (`Bookmark.bars`,
  `BookmarkCategory.color`, `MarksShelf.inkName`, `EditsLayerState.stateLine`, `ReadingMarkChoice.label`,
  `CheckShelf.heading`, `how`, `reasonNames`, `NoteCorrections.Place.text`, `PageSummaryLine.of(_:_:)`),
  `InsightsWords` (`TryFirst.title`), `WorkspaceWords` (`ScoreController.Ink.labelKey` and `color`, `SelectionNext.items`,
  `Item`) and `RollPickSwitch` (`RollPickShape.label`). `SelectionNext.steps` tells a typed `Move`; `ExpandEntry`'s
  keys and icon are `PlaybackWords`'; `HighlightInk`'s colours `PlatformMeasures`'; `ScoreLargerNotes` hands an
  engraving's failure to the root (`ScoreController.notEngraved`); `DraftVisitPieces` takes its `close` from the screen;
  the concert mode's part of the old screen moved to `ScoreWorkspaceReactions`, so `ScoreConcert` is the page's part
  alone. `InkInput` is kept: it draws the stroke in the style the score hands it.

## At the cutover (stage 1)

Stage 0 ends here. What it did not split is split by stage 1 as it deletes the old interface, in the same switch: each
file below keeps what its plan names and loses the rest, its tests rewritten with the interface they test. These are
left because they meet the old interface where only Andrei may change the tests (the UX baseline reads their state:
`SelectionModel`, `AssistantController`, the score's `notice` keys, `SourcesToast`), because a stored `@Published`
cannot move into an extension (the toasts, `panelOpen`), or because their words are built and read by tests that go
with the old interface (`Transcriber.Heard`, `PhotoReadings.Page.failed(message:)`, `refusal(otherwise:)`).

### What a new screen builds on

- The piece: `OpenPiece`, `PieceCore` and the answers (Platform), `ProjectFiles` saving, `LibraryModel` and `LibrarySync`.
- The engraving pipeline: `Engraver`, `ScoreRender` (`RenderQueue`), `ScoreLargerNotes` (layouts for the screen),
  `NotesPicture` (the notes' last picture for the way back from the PDF), the score page's port (`ScorePage`,
  `PageEvent`, `PageCommand`), and the root `ScoreController` once split (below).
- Selection: `SelectionModel` (once split), `SelectionHistory`, `Phrases`, `PlaceSelection` (once split),
  `SelectionNext` («Дальше», «С фразы N»), `StylusRules`.
- Playback: `Player`, `PlaybackEngine`, `TempoSetting`, `Metronome`, `FocusModel`, `PositionTransport`, `PlayheadDrag`.
- Reading: `PageViewSettings`/`PageViewModel`, `ScreenPage`, `PageTurnInput`, `ScorePaging` (once split), `PdfNotes`
  (`Landing`, `OtherView`, `PageMap`).

### UI, deleted at the cutover, and what they leave behind

- `Workspace/ScoreWorkspace` and its parts (`ScoreWorkspaceReactions`, `ScoreWorkspaceSources`, `ScoreWorkspaceDrafts`,
  `ScoreWorkspaceFollowing`, `ScoreWorkspaceLife`), `ScoreScreenPanels`, `ScoreScreenSources`, `TopBar`: the old
  screen's composition, its panels (`PanelState`) and the reactions in the old view's order. The new screen re-homes
  what they do that is not interface, from these methods: saving (`save`, `disappeared`, `scenePhaseChanged`,
  `editsKept`), the resume point (`resume`, `keepResume`), the Notes view kept for the way back (`notesViewNow`,
  `keepNotesView`, `returnToNotesView`), the switch of views (`showPdf`, `openElsewhere`, `handOverForLanguage`,
  `pickView`), the playback model (`applyModel`, `playRangeChanged`) and the controllers' wiring (`wire`).
- The guitar version leaves the app (ADR 0041, decision 5; music-core keeps it): `ScoreGuitar`, `ScoreGuitarDraft`,
  `Fretboard`, `FretboardBoard`, `GuitarCards`. Their calls in kept files go with them: `ScoreController.guitar`
  (`open`, `forgetLayouts`, `pickOnGuitar`), `ScoreLargerNotes` (`guitar.showing`), `ScoreDraftPlaces`
  (`guitar.moveCard`, `closeCard`); Platform's `GuitarAnswer` and `GuitarChoice` stay as music-core's port.
- The old piece map and its harmony scheme (plan, «Что удаляется» 6): `DnaBookmarks`, `DnaIntro`, `DnaPlaying`,
  `DnaSchemeCards`, `DnaWork`, `HarmonyScheme`, `HarmonySchemeLayout`, `HarmonySchemeView`, `HarmonySchemeArt`;
  music-core's `dna` stays read by `DnaMap` and `HarmonyMap`.
- The doors and the first hints (plan, «Что удаляется» 6): `DoorPath` (the path memory stays music-core's, `path` and
  `path.step` through `PathAnswer`), `FirstHints`, `TryFirstRows`, `DraftMap`.
- The old chat's and Add piece's surfaces: `AskField` (`AskFlow`, `KeyboardRoom`, `DSFieldLook`), `ChatFollow`,
  `AddPiece` (`AddPieceWay` is the old menu; what opens is `OpenPiece.openable` and `PhotoPiece.images`), `SourcesRows`.

### Split, file by file

- `Assistant/AssistantController`: `panelOpen`, `listShown`, `unsentInPanel` and their calls go with the panel (about
  30 callers, `AssistantBaselineTests` among them); the conversations, the relay and the drafts stay.
- `Import/FolderImport`: `FolderImportModel` stays (the folders, the recheck, the playlists kept here, the job left
  unfinished) without `problem`'s words and the sheets' state (`review`, `lost`); `FolderImportLayer`,
  `FolderLostSheet`, `FolderMenuItems`, `KeepPlaylistToggle` go.
- `Import/PhotoReading`: `PhotoReader`'s problem and a page's failure typed as `ScanProblem` (today words, which
  `PhotoReadings.Page.failed(message:)` stores and `ScanTests` build), `readAll(text:)` without `text`.
- `Import/Recording`: `RecordingSound`, `HeardRecording`, `RecordingParts` stay; `Transcriber.Heard`,
  `RecordingProblem`, `RecordingHearing`'s progress and `RecordingChooser.blocker` typed (today words, built and read by
  `PartHearingTests` and `AddPieceTests`).
- `Ink/PenTools`, `Ink/PencilPalette`: `PenSizes`, `PenHolder`, `PencilGesture`, `PencilGestures`, `WindowHover`,
  `PencilPaletteCall` stay (`highlighterAlpha`, the old kit's `amber-tint`, handed in); the palettes' views and layout
  go. `Ink/PdfInk`, `Ink/PenModel`: the inks' colours (`DesignTokens.dynamicColor`) handed in as the live stroke's
  style is. `Ink/PenState`, `Playback/Practice`: their `labelKey`s go to the interface (found in this part; they were
  listed `KEEP`).
- `Insights/DnaModel`: `DnaMap` stays; `Key.name`, `Cadence.kind`, `functionLetter` and its other words go.
  `Insights/HowToPlay`: the rules `InsightsController` and `TryFirst` read (`lens`, `figures`, `simpler`) stay;
  `HowToPlayRows`, `SimplerButton` go. `Insights/PieceMemo`: `MapTempo` stays; `PieceMemo` and its view go.
- `Marks/Bookmarks`: `ContentsController`'s bookmark calls stay; the drawer's state and its five views go.
  `Marks/CheckModel`, `Marks/MarksModel`: state and calls stay; `text` (the labels sent to the page, `edits.off`, the
  layers' names), the notice keys and `FacadeAnswer.problem` go with the root's notice and problem line.
- `Pdf/PdfController`, `Pdf/PieceSplitter`: `problem` and `layerStatus` typed. `Pdf/PdfPagesView`, `Pdf/PdfPaging`:
  the PDF view and its paging stay; the old kit's gap and colours (`desk`, `hairline`, the bookmark tab's `ink-carmine`,
  `r-xs`) and `Typing` handed in. `Pdf/PieceParts`: the rows, the split and the links stay; `PartRowsProblem.text`
  and `title(of:text:)` go.
- `Reference/ReferenceChordsScales`, `Reference/ReferenceLookup`: `SoundingChoice`, `ReferenceSounding`,
  `ReferenceController`'s part, `ReferenceRoot`, `ReferenceLookup` stay; the views go.
- `Roll/RollController`: the roll page's port stays; `text` and `labels(_:)` (the words sent to the page) handed in.
  `Roll/RollTools`: `RollPlace` and `RollPick` stay; `RollDrawerHeight`, `RollZoom`'s words and the views go.
- `Selection/SelectionModel`: the selection, its history, the phrases and their edits stay; `toast` and `toastKey`,
  `phraseToast`, `phraseOffer`, `holdHint`, `menuPlace` and `FacadeAnswer.problem` go with the old screen
  (`PhrasesBaselineTests` and `SelectionModelTests` read them on the model). `Selection/PlaceSelection`: the place rule
  stays; the zoom margin (`s-6`) handed in, the refusals' notice keys go with the root's notice.
  `Selection/SelectionTools`: `StylusRules`, `SelectBy` stay; `RingModes`, `MenuDrag` and the views go.
- `Sources/SourcesController` with `SourcesDrafts`, `SourcesFrame`, `SourcesRecognising`, `SourcesHandover`: the layers,
  the sheet's operations, recognising and the drafts' steps stay; `text`, `status` and `SourcesToast.text` (words),
  `toastText`, `frameToast`, `refusal(otherwise:)` typed. `Sources/SourcesModel`, `SourceLayers`, `Originals`,
  `OriginalsController`, `DraftAnchors`, `DraftSeams`, `DraftTechniques`, `DraftStructure`: the models stay, their word
  functions (`markers(_:)`, `label`, `title`, `status`, `addedStatus`, `operationName`, `line`, `OriginalBadge.text`)
  go. `Sources/DraftSheet`: `DraftChoice` and `DraftAddedElsewhere`, which `SourcesController` reads, stay without
  their words; `DraftSheet` and `DraftElsewhereToast` go.
- `Workspace/ScoreController`: the page port, the render, the page's events and the engraving stay; `text`, `Notice`
  (keys), `problem` (words; `notEngraved` is its one way in for an engraving), `phraseMenu`, `markHeight` and the
  guitar go. Its parts `ScorePageLayout`, `ScoreSelecting`, `ScorePaging` and its phrases' signs `PhraseSignsModel`: the
  page calls stay; the labels from the root's `text` and `Typing` handed in, the selection menu's calls (`menuSize`,
  `moveMenu`, `menuShown`, `clearLeft`) go with the page contract's menu, `PhraseMarkMenu`, `PhraseEditToast`,
  `PhraseOfferCard` go. `ClosedNotes`: the class stays; its `ScoreWorkspace` part goes, its label is handed in.
  `ScoreFingering` (`FingeringModel`), `ScoreKey` (`KeyViewModel`), `ScoreMarkedReading` (`MarkedPages`, `MarkedPlan`,
  `MarkedReading`), `ScoreUnreadPages` (`UnreadPage`), `DraftPlaceChanges` (`DraftOnRequest`, `DraftPlaceChange`,
  `DraftTempoChoice`), `PageViewMenu` (`LargerNotesChoice`): the models stay with typed refusals; `KeyWords`, the
  `text:` parameters, `MarkedReadingCheck`, `UnreadPagesCheck`, `ViewButton`, `PageViewMenu` and the
  `ScoreWorkspace` and `ScoreScreenContent` parts go.

## The files (`src/ipad/App/MotiffLab`, by folder)

Made by a scan (views, words and tokens, presentation state) and read by hand where it was unsure; part 4 read every
file left `MIXED` and gave it a plan (above), and moved four `KEEP` files that still named the old kit or its keys.

### KEEP (152)

- `Account/`: About, Account, CloudSync, Environments, OnlineProjects, PlaylistsSync, ProfileController, SyncConflict, TestLibrary
- `Assistant/`: AnswerLinks, AssistantChat, AssistantDraftPlace, AssistantDrafts, AssistantPractice, AssistantRelay, AssistantStates, AssistantStore, AssistantTurns, Dictation
- `Import/`: FolderPlan, FolderReview, FolderScan, ImportFolders, ImportJob, PartHearing, PhotoCapture, PhotoPages, PhotoReadings, PhotoReview, Recognition, RecordingPiece, Scan, ScanCrops, ScanJobs, ScanMarkedPages, ScanPageAgain, ScanParts, VectorPages
- `Ink/`: InkGeometry, InkInput, InputRules, InteractionMode
- `Insights/`: Circle, HarmonyMap, InsightsController, InsightsModel, TryFirst, TryFirstMemory
- `Library/`: AwayPieces, LibraryModel, LibraryPlaylists, LibraryShelf, PieceMemoLines, PiecePictures, RecentPieces
- `Marks/`: BookmarkShelf, Check, CheckPageStart, EditsLayer, HighlightPaint, Marks, ReadingMarks
- `Pdf/`: PdfNotes
- `Platform/`: AccessToken, AppLanguage, BackgroundTime, BarBeat, BundleSchemeHandler, CheckPageEntry, Connection, DeviceSettings, DraftAnswers, EngineKeeper, Engraver, FingeringAnswer, FormSection, GuitarAnswer, GuitarChoice, HighlightInk, IdeasAnswer, InterfaceLanguage, KeyArc, KeyChoice, MusicCore, OnlineFailure, OpenPiece, OriginalSounds, PageTurnInput, PageViewSettings, PathAnswer, PieceAnswers, PieceChoice, PieceCore, PieceCoreCalls, PlaylistsRecord, ProbeCounts, ProjectFiles, Recolouring, RecordingFrameAnswer, ReferenceStart, RollPage, ScanReview, ScorePage, ScreenPage, StarterPieces, VersionEntry, ViewStates, WebContentWatch
- `Playback/`: EngineReport, Expand, FocusModel, Instrument, Metronome, PlacesInTurn, PlaybackEngine, PlaybackPosition, PlaybackScore, Player, PlayheadDrag, PositionTransport, Tempo, TempoRamp
- `Reference/`: Reference, ReferenceExplorer, ReferenceNotation, ReferenceOpening
- `Roll/`: RollPlace
- `Selection/`: Phrases, SelectionHistory
- `Sources/`: KeptCopies, OtherPieceDrafts, RecordingFrameChoice, Versions (and the old recording player, gone in stage 2, above)
- `Workspace/`: DraftVisitPieces, LibrarySync, NotesPicture, PieceIntro, RecordingWave, ScoreColouring, ScoreConcert, ScoreDraftPlaces, ScoreFocus, ScoreInput, ScoreLargerNotes, ScoreMarks, ScorePlayheads, ScorePractice, ScoreRender, ScoreScreenViews, ScoreVersions, SelectionNext

### SPLIT AT THE CUTOVER (55)

- `Assistant/`: AssistantController
- `Import/`: FolderImport, PhotoReading, Recording
- `Ink/`: PdfInk, PenModel, PenState, PenTools, PencilPalette
- `Insights/`: DnaModel, HowToPlay, PieceMemo
- `Marks/`: Bookmarks, CheckModel, MarksModel
- `Pdf/`: PdfController, PdfPagesView, PdfPaging, PieceParts, PieceSplitter
- `Playback/`: Practice
- `Reference/`: ReferenceChordsScales, ReferenceLookup
- `Roll/`: RollController, RollTools
- `Selection/`: PlaceSelection, SelectionModel, SelectionTools
- `Sources/`: DraftAnchors, DraftSeams, DraftSheet, DraftStructure, DraftTechniques, Originals, OriginalsController, SourceLayers, SourcesController, SourcesDrafts, SourcesFrame, SourcesHandover, SourcesModel, SourcesRecognising
- `Workspace/`: ClosedNotes, DraftPlaceChanges, PageViewMenu, ScoreController, ScoreFingering, ScoreKey, ScoreMarkedReading, ScorePageLayout, ScorePaging, PhraseBoundaryEdit, PhraseSignsModel, ScoreSelecting, ScoreUnreadPages

### UI (186)

- `Account/`: AboutPanel, AccountPanel, AccountWords, EnvironmentPanel, Licences, OnlineShelf, ProblemReport, ProfileEditor, TestLibraryPanel
- `Assistant/`: AnswerLinkViews, AskField, AssistantContextual, AssistantDraftCard, AssistantPanel, AssistantPracticeChip, AssistantSide, ChatFollow, DictationButton
- `Import/`: AddPiece, DocumentCamera, FolderFoundSheet, ImportBanner, ImportWords, PhotoReadingPanel, PhotoReviewScreen, ProTag, RecognitionViews, ScanPanels, ScanProgressBar, UnreadPagesRetry
- `Ink/`: PenPalette
- `Insights/`: CircleDrawing, DnaBookmarks, DnaCards, DnaHarmony, DnaIntro, DnaLanes, DnaPlayhead, DnaPlaying, DnaScheme, DnaSchemeCards, DnaScreen, DnaWork, FactRow, HarmonyReturns, HarmonyScheme, HarmonySchemeLayout, HarmonySchemeView, InsightsStream, InsightsWords, KeyCircleCard
- `Library/`: AwayPieceSheet, LibraryList, LibraryPanel, LibraryShelfView, LibrarySwipe, LibraryTabs, LibraryWords, PieceCard, PiecePropertiesSheet, PlaylistDialogs, PlaylistViews, StarterShelf
- `Marks/`: CheckDrawer, EditsLayerSection, MarksViews, MarksWords, ReadingMarksViews, ScanReviewBlock
- `Pdf/`: PdfContents, PdfMore, PdfNotesSwitch, PiecePartsSheet
- `Platform/`: BackgroundReading, CheckBox, CheckedMenuRow, ChordCard, ConcertCover, Design, FieldLook, FlowLayout, ItemReach, MoreItem, MotiffLabApp, PageStepper, PieceRoom, PlatformMeasures, PlatformWords, PopoverShield, ScreensHook, SegmentedChoice, SheetLook, TypingFocus, UIText
- `Playback/`: CycleControl, MetronomePill, PlaybackWords, PositionTransportView, TempoControl
- `Reference/`: ChordGlance, ReferenceCard, ReferenceExplorerView, ReferenceNotationView, ReferenceSheet
- `Roll/`: DrawerFrame, RollDrawer, RollPickSwitch
- `Sources/`: DeleteOriginalDialog, FrameChoiceViews, MarkerPopover, OriginalsViews, PerformancePlayer, SourcesDialogs, SourcesRecognise, SourcesRows, SourcesSwitch
- `Workspace/`: DoorPath, DraftAnchorCard, DraftAssistant, DraftBridgeCard, DraftMap, DraftPlaceCard, DraftSeamCard, DraftStructureControls, FingeringCard, FirstHintStrip, FirstHints, FirstPiecePage, FocusBar, Fretboard, FretboardBoard, FretboardDrawer, GesturesSheet, GuitarCards, GuitarTrials, HarmonySchemeArt, HearingSwitch, InsightsSheet, InstrumentMenu, KeyButton, KeyMenuRow, LibraryLaunch, LibraryOnline, LibraryView, ModeButton, MorePanel, NotesPictureView, PanelState, PdfScreen, PdfScreenBar, PdfScreenReading, PdfScreenSources, PieceIntroStrip, PieceScreen, Pill, PillItems, RecordingFrameInfo, RecordingScreen, RecordingWaveView, ScoreBar, ScoreDraftViews, ScoreGuitar, ScoreGuitarDraft, ScoreScreen, ScoreScreenAnswers, ScoreScreenBars, ScoreScreenPanels, ScoreScreenReactions, ScoreScreenRoll, ScoreScreenSources, ScoreWebView, ScoreWorkspace, ScoreWorkspaceDrafts, ScoreWorkspaceFollowing, ScoreWorkspaceLife, ScoreWorkspaceReactions, ScoreWorkspaceSources, SelectionActions, SelectionCard, SettingsSheet, ShelfHistory, SourcesSheet, Strips, TopBar, TryFirstRows, WorkspaceWords
