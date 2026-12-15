# v2.0 «Полка»: the kept layer

Status: current, 2026-12-15 (stage 0, parts 1 to 3: storage, library, cloud sync; playback, platform; scan, import, assistant). Replaces nothing. Follows ADR 0041 (PR #997).

Version 2.0 replaces the whole iPad interface. Stage 1 deletes every old interface file in one switch and builds the new
screens; only code with no interface survives. Stage 0 makes that code independent of the old interface first, with no
visible change. This file is the list stage 1 works from.

## Rules for kept code

A kept file (`KEEP`) names no `UIText` (the old `Words/*.json`), no old design token (`DesignTokens`, `Color.ds`,
`CGFloat.ds`, `dsType`, `DSButtonStyle`, `Icon`), no SwiftUI view, and holds no presentation state (which panel, sheet,
toast, menu or tab is open). What it has to tell the player it tells as a typed code (an enum, with associated values
where needed); the interface words it. The interface's language is `Platform/AppLanguage`, music-core's words
(`FacadeAnswer.message`, a refusal's "message") and the system's (`localizedDescription`) are data, not interface text.

The old interface reads the codes through words adapters, files named `<Folder>Words.swift` (`PlatformWords`,
`AccountWords`, `LibraryWords`): they give the old API by its old names (`message`, `problem`, `playlistsNote`,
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
`AssistantDraftCard`, `DictationButton`), and a folder edge that moved with its code moved its baseline entry.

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

## What remains (later pull requests)

By area, the `MIXED` files below:

- Import: `PhotoReading` (`PhotoReader` keeps its problem and a page's failure as words, `readAll(text:)`), `AddPiece`
  (`AddPieceWay` with its menu), `FolderImport` (`FolderImportModel` with its sheets), `Recording` (the transcriber
  with `ProTag`).
- Assistant: `AssistantController` (`panelOpen`, `listShown`, `unsentInPanel` and their calls: about 30 callers, the
  baseline's tests among them, read them on the controller, and an extension cannot hold the stored state, so it moves
  with the callers in stage 1), `AskField`, `AssistantPractice`, `ChatFollow`.
- Piece and workspace: `ScoreWorkspace`, `ScoreController` and their extensions, `SourcesController` and its
  extensions, `SelectionModel` (`toast`, `menuPlace`), the models of Marks, Pdf, Insights, Roll and Reference that say
  words (`text:` parameters, `UIText.current`).
- Outside the feature folders: `src/ipad/App/Web` and the shared TypeScript stay; every `Words/*.json` and
  `src/shared/wwwroot/i18n` go with `UIText` unless the new interface takes them over.

## The files (`src/ipad/App/MotiffLab`, by folder)

Made by a scan (views, words and tokens, presentation state) and read by hand where it was unsure; a later pull
request that splits a `MIXED` file moves it here.

### KEEP (141)

- `Account/`: Account, CloudSync, Environments, OnlineProjects, PlaylistsSync, ProfileController, SyncConflict, TestLibrary
- `Assistant/`: AnswerLinks, AssistantChat, AssistantDraftPlace, AssistantDrafts, AssistantRelay, AssistantStates, AssistantStore, AssistantTurns, Dictation
- `Import/`: FolderPlan, FolderReview, FolderScan, ImportFolders, ImportJob, PartHearing, PhotoCapture, PhotoPages, PhotoReadings, PhotoReview, Recognition, RecordingPiece, Scan, ScanCrops, ScanJobs, ScanMarkedPages, ScanPageAgain, ScanParts, VectorPages
- `Ink/`: InkGeometry, InputRules, InteractionMode, PdfInk, PenModel, PenState
- `Insights/`: HarmonyMap, InsightsController, InsightsModel, TryFirstMemory
- `Library/`: AwayPieces, LibraryModel, LibraryPlaylists, LibraryShelf, PieceMemoLines, PiecePictures, RecentPieces
- `Marks/`: CheckPageStart, HighlightPaint
- `Platform/`: AccessToken, AppLanguage, BackgroundTime, BarBeat, BundleSchemeHandler, CheckPageEntry, Connection, DeviceSettings, DraftAnswers, EngineKeeper, Engraver, FingeringAnswer, FormSection, GuitarAnswer, GuitarChoice, HighlightInk, IdeasAnswer, InterfaceLanguage, KeyArc, KeyChoice, MusicCore, OnlineFailure, OpenPiece, OriginalSounds, PageTurnInput, PageViewSettings, PathAnswer, PieceAnswers, PieceChoice, PieceCore, PieceCoreCalls, PlaylistsRecord, ProbeCounts, ProjectFiles, Recolouring, RecordingFrameAnswer, ReferenceStart, RollPage, ScanReview, ScorePage, ScreenPage, StarterPieces, VersionEntry, ViewStates, WebContentWatch
- `Playback/`: EngineReport, Expand, FocusModel, Instrument, Metronome, PlacesInTurn, PlaybackEngine, PlaybackPosition, PlaybackScore, Player, PlayheadDrag, PositionTransport, Practice, Tempo, TempoRamp
- `Reference/`: Reference, ReferenceExplorer, ReferenceOpening
- `Selection/`: Phrases, SelectionHistory
- `Sources/`: KeptCopies, OtherPieceDrafts, RecordingListening
- `Workspace/`: DraftVisitPieces, LibrarySync, PieceIntro, ScoreColouring, ScoreConcert, ScoreDraftPlaces, ScoreFocus, ScoreInput, ScoreLargerNotes, ScoreMarks, ScorePlayheads, ScorePractice, ScoreRender, ScoreScreenViews, ScoreVersions, ScoreWorkspaceDrafts, ScoreWorkspaceFollowing, ScoreWorkspaceLife

### MIXED (97)

- `Account/`: About
- `Assistant/`: AskField, AssistantController, AssistantPractice, ChatFollow
- `Import/`: AddPiece, FolderImport, PhotoReading, Recording
- `Ink/`: InkInput, PenTools, PencilPalette
- `Insights/`: Circle, DnaBookmarks, DnaIntro, DnaModel, DnaPlaying, DnaSchemeCards, DnaWork, HarmonyScheme, HarmonySchemeLayout, HarmonySchemeView, HowToPlay, PieceMemo, TryFirst
- `Marks/`: BookmarkShelf, Bookmarks, Check, CheckModel, EditsLayer, Marks, MarksModel, ReadingMarks
- `Pdf/`: PdfController, PdfNotes, PdfPagesView, PdfPaging, PieceParts, PieceSplitter
- `Reference/`: ReferenceChordsScales, ReferenceLookup, ReferenceNotation
- `Roll/`: RollController, RollPlace, RollTools
- `Selection/`: PlaceSelection, SelectionModel, SelectionTools
- `Sources/`: DraftAnchors, DraftSeams, DraftSheet, DraftStructure, DraftTechniques, Originals, OriginalsController, RecordingFrameChoice, SourceLayers, SourcesController, SourcesDrafts, SourcesFrame, SourcesHandover, SourcesModel, SourcesRecognising, SourcesRows, Versions
- `Workspace/`: ClosedNotes, DoorPath, DraftMap, DraftPlaceChanges, FirstHints, Fretboard, FretboardBoard, GuitarCards, HarmonySchemeArt, NotesPicture, PageViewMenu, RecordingWave, ScoreController, ScoreFingering, ScoreGuitar, ScoreGuitarDraft, ScoreKey, ScoreMarkedReading, ScorePageLayout, ScorePaging, ScorePhraseEdits, ScorePhraseMarks, ScoreScreenPanels, ScoreScreenSources, ScoreSelecting, ScoreUnreadPages, ScoreWorkspace, ScoreWorkspaceReactions, ScoreWorkspaceSources, SelectionNext, TopBar, TryFirstRows

### UI (137)

- `Account/`: AccountPanel, AccountWords, EnvironmentPanel, Licences, OnlineShelf, ProblemReport, ProfileEditor, TestLibraryPanel
- `Assistant/`: AnswerLinkViews, AssistantContextual, AssistantDraftCard, AssistantPanel, AssistantSide, DictationButton
- `Import/`: DocumentCamera, FolderFoundSheet, ImportBanner, ImportWords, PhotoReadingPanel, PhotoReviewScreen, RecognitionViews, ScanPanels, ScanProgressBar, UnreadPagesRetry
- `Ink/`: PenPalette
- `Insights/`: DnaCards, DnaHarmony, DnaLanes, DnaPlayhead, DnaScheme, DnaScreen, FactRow, HarmonyReturns, InsightsStream, KeyCircleCard
- `Library/`: AwayPieceSheet, LibraryList, LibraryPanel, LibraryShelfView, LibrarySwipe, LibraryTabs, LibraryWords, PieceCard, PiecePropertiesSheet, PlaylistDialogs, PlaylistViews, StarterShelf
- `Marks/`: ScanReviewBlock
- `Pdf/`: PdfContents, PdfMore, PiecePartsSheet
- `Platform/`: BackgroundReading, CheckBox, CheckedMenuRow, ChordCard, ConcertCover, Design, FieldLook, FlowLayout, ItemReach, MoreItem, MotiffLabApp, PageStepper, PieceRoom, PlatformMeasures, PlatformWords, PopoverShield, ScreensHook, SegmentedChoice, SheetLook, TypingFocus, UIText
- `Playback/`: CycleControl, MetronomePill, PlaybackWords, PositionTransportView, TempoControl
- `Reference/`: ChordGlance, ReferenceCard, ReferenceExplorerView, ReferenceSheet
- `Roll/`: DrawerFrame, RollDrawer
- `Sources/`: DeleteOriginalDialog, OriginalsViews, PerformancePlayer, SourcesDialogs, SourcesRecognise, SourcesSwitch
- `Workspace/`: DraftAnchorCard, DraftAssistant, DraftBridgeCard, DraftPlaceCard, DraftSeamCard, DraftStructureControls, FingeringCard, FirstHintStrip, FirstPiecePage, FocusBar, FretboardDrawer, GesturesSheet, GuitarTrials, HearingSwitch, InsightsSheet, InstrumentMenu, KeyButton, KeyMenuRow, LibraryLaunch, LibraryOnline, LibraryView, ModeButton, MorePanel, PanelState, PdfScreen, PdfScreenBar, PdfScreenReading, PdfScreenSources, PieceIntroStrip, PieceScreen, Pill, PillItems, RecordingFrameInfo, RecordingScreen, ScoreBar, ScoreDraftViews, ScoreScreen, ScoreScreenAnswers, ScoreScreenBars, ScoreScreenReactions, ScoreScreenRoll, ScoreWebView, SelectionActions, SelectionCard, SettingsSheet, ShelfHistory, SourcesSheet, Strips

