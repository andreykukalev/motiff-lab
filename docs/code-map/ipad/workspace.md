# Code map: iPad `Workspace/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Workspace`. The only folder that knows several
features. Since the 2.0 cutover (ADR 0041, `docs/v20-kept-layer.md`) it holds the app, the two screens of «Полка», each
with its own map, and the kept parts of the old score screen: `ScoreController` and its parts, which both 2.0 screens'
sessions drive, and models a later stage shows. Here the folder's files by map and the rules that hold across them.

## Files

- The app: `MotiffLabApp.swift` (the root is `PolkaLibraryRoot`, no switch; the score page's web view prewarmed at launch).
- The library of «Полка» ([polka-library](polka-library.md)): `PolkaLibrary/`.
- The piece screen of «Полка» ([polka-piece](polka-piece.md)): `PolkaPiece/`.
- What the screens of «Полка» share ([polka-shared](polka-shared.md)): `PolkaShared/`, with the one frame both screens
  of a piece are laid out by. The screens stand in a line (library, intake, notes, recording, shared), each using only
  those after it, which the `dependencies` check keeps.
- The draft's sheet of «Полка» ([polka-draft](polka-draft.md)): `PolkaPiece/PolkaDraft*.swift`.
- The recording's screen of «Полка» ([polka-recording](polka-recording.md)): `PolkaRecording/`.
- A recording that comes from outside ([polka-intake](polka-intake.md)): `PolkaIntake/` with `VideoSoundSession.swift`:
  a file shared or opened with the app, a video's sound, a protected file refused, the sound brought back.
- Kept models the old screen owned ([screen](workspace-screen.md)): `LibrarySync`, `PieceIntro`, `ClosedNotes`,
  `SelectionNext`, `SheetPicture`, `PiecesAhead`, `FirstSheets`, `RecordingWave`, `RecordingLevelsCache`, and beside them the recording screen's rules
  `RecordingWaveRows`, `RecordingWaveLayout`, `RecordingSoundChoices`, `RecordingWorkKeeper`, `RecordingEntries`
  and the walk's `RecordingSeed`; `WorkedPieceSeed`, the walk's piece worked at, and its takes `WorkedTakesSeed`, and `WalkMicrophone`, a microphone that
  hears a tone for the walk (`-ml-screens-microphone`).
- Packages of pieces (0051, [package-file](../../package-file.md)), no screen yet: `PackageSending.swift` (`PackageItem`, what of a
  piece is on this iPad; `PackageChoice`; `PackageSending.make`, the one way a package is made) and `PackageArrivals.swift`
  (`PackageArrivals`: `contents(of:)`, `add`, `takeBack`, `unmark`; the one writer of a package's project files, sounds and playlist into the
  library; `PackageAdded`, what to show and take back; `PackageContents.room`, the space it needs). Tests: `PackageLibraryTests`, `PackageCoreTests`.
- Controller ([controller](workspace-controller.md)): `ScoreController`, `ScoreColouring`, `ScoreDoubts`, `ScoreInput`,
  `ScoreMarks`, `ScorePageLayout`, `PalmTouches`, `PhraseSignsModel` (with `PhraseBoundaryEdit`), `LabelSignsModel`, `PlaceRings`, `ScorePlayheads`, `ScorePractice`,
  `ScoreRender`, `ScoreScreenViews`, `ScoreSelecting`, `ScoreStylus`, `SheetStylus`, `PdfStylus`, `PdfPen`, `StylusLead`, `PencilPanel`, `StylusSide`, `StylusPalette`, `PaletteArc`, `StylusHint`, `ScoreUnreadPages`, `ScoreMarkedReading`, `ScoreVersions`.
- Drafts ([drafts](workspace-drafts.md)): `DraftVisitPieces`, `DraftPlaceChanges`, `ScoreDraftPlaces`.
- Paging ([paging](workspace-paging.md), [half page ahead](workspace-paging-ahead.md)): `ScorePaging`, `ScoreConcert`;
  `ScoreTouches`, the hand's gestures over the notes that UIKit hears;
  [the lines](workspace-lines.md): `PieceLinesModel`, `MovedPages`; [key](workspace-key.md): `ScoreKey`;
  [fingering](workspace-fingering.md): `ScoreFingering`, `FingerChanges`. The guitar's view is gone ([guitar](workspace-guitar.md): its
  data only).

## The contract others may rely on

- `ScoreController` is the one owner of the score's page: what the page draws, the render queue, the page's input.
  A 2.0 screen's session (`PolkaPieceSession`) holds it and the `Player`; its views read them and call their methods,
  never a second copy of the place, the sound's position or the pages.
- A kept model with no 2.0 screen yet keeps its rules and its codes (`docs/v20-kept-layer.md`, «Rules for kept code»):
  the stage that shows it adds the view and its words, not a second model.

## The state it owns

`ScoreController`: drawing the marks and Check's flags on the page; `mode` (never nil since v0.6.5); the models it
holds. `LibrarySync`: the sync passes and what they found. `PieceIntro`, `ClosedNotes`: as their map says. The two
screens: as their maps say.

## Baseline entries that protect it

UX baseline: the `VIEW-*` entries of `docs/ux-baseline.md` named the old screen's panels; their tests went with it, and
stage 1's draft (`product/v20/stage1-ux-baseline-draft.md`, the project files) replaces them once Andrei adopts it.
Quality ratchet: none for this folder's kept files.
