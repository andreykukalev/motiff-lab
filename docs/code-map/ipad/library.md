# Code map: iPad `Library/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `AwayPieceSheet`, `LibraryWords`, `PlaylistDialogs`, `PlaylistViews` (`.swift`) are gone with it. What is said of
them is history; the kept files' entries stand.

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Library`. Cut by model and views (W2.12, ADR 0031,
v1.6 i-11b); the screen that composes it is `Workspace/LibraryView` ([`workspace-screen.md`](workspace-screen.md)). Since
the library on call (spec `product/specs/library-on-call.md`, Andrei 2026-12-01) the app opens on the piece left last, the
library is a panel over it (`LibraryPanel`) and `LibraryView` is «Вся библиотека». Version 2.0's library ([polka-library](polka-library.md))
is built on the same model and shelf rules, under `-ml-polka` until the cutover.

## Files

- `LibraryModel.swift`: `LibraryModel`, the library's model (main actor, `ObservableObject`; `reload` first copies
  aside the files an earlier build wrote, `EarlierCopies.keepAll`): the project files of the
  environment's folder and their summaries (`reload`, the newest reading wins; `ProjectFileCache`, each read with its drafts counted,
  `PieceSummary.read(_:drafts:)`, v1.13), the shelf made from
  them (`entries`, `composers`, `tags`, `tagsByUse` for the column's three most used, `playlists`, `query`, `picked`, and `tab`, kept in `library.tab`: another tab
  forgets the playlist picked and starts from A), the piece on screen (`piece`, which calls `pieceLeft` as it gives way
  to the library or another piece, where sight-reading ends, E-concert-8, and puts it first in `recent`), the pieces opened last (`recent`,
  `delete` (the one way a piece is deleted: its file, its line, its place on the playlists, its takes and its conversations with the assistant on this iPad, `TakesStore` and `ConversationFiles`, `removeAll`),
  `recentItems` for «Недавние», `closeOpen` for the piece that sounds under the library, `lastPiece` and `reopenLast` for the launch; a deleted piece or a file gone leaves them), a PDF not
  found where it lies (`away`), the line under the header (`failure`, a `LibraryProblem`, and `showProblem`) and
  `opening`; no words (v2.0 stage 0): it is made with the interface's `language`, and `LibraryWords.swift`, the old
  interface's, gives `problem`, `playlistsNote`, `text`, `init(text:)` and `openStarter(_:)` (the tag's word). Made with the folder,
  the defaults, how a file is removed and the recognition's `opened` (Import's queue, handed in), which `piece` alone
  tells the file on screen (and an open under way the file it reads).
- `LabelCatalogue.swift` (2.0 PR 8, decision record 0044): `LabelCatalogue`, the labels of приёмы across the library,
  owned by the library's root: `listed` (music-core's `library.labels`, read again as `LibraryModel.entries` change),
  worked out each time from `pieces` (the library's files in order with `PieceSummary.labels`, or for the piece on the
  screen what it has now: `keep`, until `saved`, which keeps the words too) and the labels' `words` (`Platform/LabelWordsRecord`); `search`, `places(of:order:)`, `spelled`, `files(with:)`,
  `next(of:order:after:)`, `file(of:)` (a place's piece by its key, the file's path), `places(in:language:)` (`project.labels`
  of a file not on the screen). `LabelNotes.swift`: `LabelNotes`, the pieces not on the screen read
  for their labelled places and opened in music-core beside it only to engrave bars from (`want`, each file once;
  `close` closes them all).
- `LibraryShelf.swift`: the shelf's values and rules: tabs («Пьесы», «Плейлисты»), sort, query, `LibraryEntry` (and
  `LibraryEntry.of`, a line from a project file and its summary; `modified` is when it was opened, the later of the file's
  `lastOpened` and this iPad's `RecentPieces.opened`, E-library-7; `recording`, the original of a piece that is only its recording, for «Ваше место»), `LibraryPage`, search, filters, order, the tags by use (`tagsByUse`, and `columnTags`: the column's `columnTagCount`
  most used with the one chosen), `byComposer` (`LibrarySection`, the panel's «По
  композитору»; the composers there, in the order by composer and in the filter go by `surname`, the one rule, 1.20), the index's letters (`indexMarks`: thinned to the lines the index has room for), `LibrarySource` (what a piece holds: sources, recognised notes, the player's marks,
  drafts, the guitar last; v1.13). Its words (`when`, the one «вчера» of a line, a panel row and a card;
  `LibrarySource.icon`, `label`) and `AwayReason.text` are in `LibraryWords.swift`.
- `LibrarySearch.swift`: the order of what any search finds (part 11, `ranked`): the titles that begin with it first, then words inside a title, then the rest; `find`, for the list under a title, has the stack's pieces first among equals.
- `RecentPieces.swift`: `RecentPiece` and `RecentPieces`, the pieces opened last on this iPad, one list
  per environment's folder in the device's settings (`library.recent.<folder>`), at most nine, the cards at most eight.
- `AwayPieces.swift`: a piece that is only a PDF whose PDF lies elsewhere: `AwayPdf` reads it there (`reading`: with
  `LinkedFile.readHere` nothing is downloaded); `LibraryPdf.of`, whether its link leads to it; what the library
  asks, `AwayPieceSheet.swift`.
- `LibraryQuery.swift`: `LibraryQuery`, what the library is narrowed to and its order, and `LibraryMaterial`, what the
  pieces hold («Материалы»: a row's five signs, `signs`, only a PDF, a PDF the iPad reads). `PdfMarks.swift` (#1428): `PdfMarks`, the checks of the
  PDFs by content (`KeptPdfCheck`) and the PDFs found not to be here, which `LibraryShelf.apply` and the rows ask (`of`,
  `holds`, `isChecked`); `LibraryEntry.pdf` (`LibraryPdf`) is a piece's key to them. Written by `Workspace/PdfChecks` alone
  ([polka-library](polka-library.md)).
- Playlists (v1.7 p-4, the score-reading spec 6; the file is `Platform/PlaylistsRecord`): `LibraryPlaylists.swift`, the
  model's edits (`createPlaylist`, `renamePlaylist`, `deletePlaylist`, `addToPlaylist`, `removeFromPlaylist`,
  `movePieces`, `keepPlaylists` for the properties' checkmarks, `openPlaylist`), each through music-core;
  `PlaylistViews.swift`: `PlaylistControls`, `PlaylistAsk`, `NewPlaylistRow`, `PlaylistTools` (Add pieces, the order,
  Edit), `PlaylistOrderList` (the drag handles, VoiceOver's Move up / Move down), `PlaylistPickingBar` («Выбрать» →
  «В плейлист…»), `PlaylistMenu` (a playlist's long press); `PlaylistDialogs.swift`: the name, taken, delete and
  `AddPiecesSheet` dialogs (`playlistDialogs`); their tick box is `Platform/CheckBox`.
- «Стопка» (1.35, brief 4.1.22), the pieces worked on now, in the musician's order: `PieceStack.swift`, its rules, pure (put,
  take off, move, a playlist's, joined, a change taken back, `following` the library's files). `HeldPieces.swift` (1.35): `HeldPieces`, `LibraryModel.held`, the one owner of which pieces are open out of sight (`left`, the stack's; at
  most 12) and of what becomes of `piece` as another takes the screen (`giveWay`) or the library lies over it: silent, its file is free for
  the sync and the reading of notes (`frees`, `inUse`), and one whose file somebody else wrote since (`PieceFileKeeper.isOwn`) is closed with
  nothing written and opens anew. `PieceFileOpening.swift`: a project file read and opened, for `LibraryModel` and `PiecesAhead`.
  `LibraryStack.swift`:
  `LibraryStack`, the one place it is changed, owned by the library's root and in the environment: `rows`, `keeping`
  (saved as a playlist or not), `offer` (what «Сделать стопкой» would do), each change answering a `StackEdit` whose
  `StackStep` `undo` takes back; it follows `LibraryModel.entries`. `PieceStackFile.swift`: its file, `.Stack.json` beside
  the project files of the environment. On all the musician's iPads (0054): `StackSharing.swift`, pure, kept in the same
  file: when each piece was put or taken off, when the order and the playlist changed (`noting`, by `LibraryStack.change`, the
  musician's changes only) and what is known online; `LibraryStack` is the sync's `SharedStackStore` ([account](account.md)).

## The contract others may rely on

- Every way of opening a piece goes through the model: `open(_:)` (Files, Add piece), `openStarter` (Für Elise and the other pieces the app carries), `openDownloaded`
  (Get it here, the download run inside the opening), `openProject` (a line, a folder's piece), `openFound`,
  and `reopen(_:)` (the piece on the screen again by itself, its PDF's notes read; only while it is still there and not being
  deleted). One at a time (`openOnce`, E-library-4): an ask meanwhile does nothing.
- A piece opened from Files (or the example) is saved as a new project file named by its title, `OpenPiece.title`
  (`ProjectFiles.newURL`; v1.5 r-2b), not by the file it came from: the score's, else since v1.13 the file's name as
  music-core cleans it (`FileNameDetails.CleanTitle`; a recording or a picture too); existing files keep their names. A PDF this iPad
  cannot show is refused by `OpenPiece.open` before it becomes a piece (E-library-2). What Files offers is
  `OpenPiece.openable`.
- `delete(_:)` is the one way a piece is deleted: a file that cannot be removed keeps its line and the library says why
  (E-library-5). The screen calls it through `Workspace/LibrarySync.deleteHereAndOnline`, which marks the piece's
  online copy to go (`CloudSync.markDeletedHere`, v1.6 c-17b) and starts a pass.

## PDF | Notes (lifecycle, `../ui-review-2026-11.md`)

- Since #1133 `switchView` and `openFile` are gone with the old interface that used them; `reopen` → `project` → `show` reads
  only that file's summary, lets the old piece go (`HeldPieces.giveWay`) as its screen gives way, swaps `piece`. The screens' own `handingOver` only keeps their save before
  they ask. The screen's model is set in its `init` (`ScoreController()` in Navigate, the handed `SourcesHandover.layers`),
  never after an await; `sources.reopen` (it holds the screen) is set only while the screen's `.task` is not cancelled,
  and `onDisappear` clears it.
- `MotiffLabScreens/SwitchUITests` (with `SWITCH_TEST`) switches it again and again; the Debug probe `ScreensProbe`
  (`Platform/ScreensHook.swift`) gives each switch's phases, from which it logs «shown» (the phase `picture`, else the
  last) and «live» (the last but the picture's `snap…` and the roll's `roll…`; `Probe.switchTimes`, v1.12), and each
  way's medians on its own (before 1.12 one median of both ways: the quickest switch to the notes).
- Quick (v1.12 switch-speed, the lead's decision 3): the notes' last picture over the page until it lands
  (`Workspace/SheetPicture`, since 1.35 for the pieces of the stack), the samples read once (`Instrument.samples`);
  the bar shows the view picked from the press (`ScoreWorkspace.viewAsked`, `PdfScreen.viewAsked`). A score page made
  ahead out of sight was tried and dropped (run 47620071158: the notes drew ~5x slower on it).
- `Baseline/SwitchReleaseTests` switches in one window: through the screens' objects (the workspace, its
  controllers and web views, the Pencil watched; the PDF's controllers and pages' view, attached), each handed over by
  its switch; and the real `ScoreScreen` and `PdfScreen` hosted and swapped as `navigationDestination(item:)` does, once
  while the PDF still loads. It checks those objects are freed and the window's recognizers do not grow; not SwiftUI's
  own memory beyond them, WebKit's or music-core's, nor a switch's time.

## Playlists (v1.7 p-4)

- `reload` moves the pieces' `metadata.playlists` into the folder's playlists file, each piece once
  (`PlaylistsRecord.move`, in the library's order: every piece the first time, then any read later still naming them;
  `open` does so for an earlier build's project file opened from Files), then `reloadPlaylists` reads it
  (`shelfPlaylists`, `playlistsFile`: `PlaylistsFileState` readable, later build or damaged; `playlistsEditable`,
  `playlistsNotice`, the one quiet line, E-playlists-6) and re-keys a piece known by another id before
  (`playlists.rekey`); the screen gives the file to every sync pass and calls `reloadPlaylists` after it. `delete`
  forgets the piece on every playlist (`playlists.forget`).
- What a piece is on is `playlistNames` (by project id), never `PieceSummary.playlists` (only the move reads that);
  `LibraryEntry.playlists`, the filter, the column, `PieceFamily` and «Держать на этом iPad» read it.
- The stack changes only through `LibraryStack`, and a change is shown once it is written. One saved nowhere becomes a
  playlist before another takes its place (E-stack-1), so whatever replaces it goes through `replace`.
- A playlist picked opens in its own order (`LibrarySort.own`, `LibraryGroup.order`); an empty one stays.

## The state it owns

`LibraryModel` alone writes the files' list, the summaries, the shelf, the playlists shown, the piece on screen, the pieces opened last and `opening`; the views get
bindings to `tab`, `query`, `picked`, `piece` (Back) and `away`. The screen keeps only what it presents (sheets, the
search's focus, picking to recognise) and the copies online.
 `LibraryStack` alone writes the stack and its file, for the sync too (`keep`, only over the stack it read).

## Baseline entries that protect it

UX baseline: `VIEW-01`, `VIEW-02` (switching PDF | Notes), `ADD-01` (reads `AddPieceWay.openable`), `ADD-03`, `LIB-01`, `LIB-02` (the first-launch page; «Начать с классики» since v1.17); `PieceCard.kind` is read by `Baseline/AddPieceBaselineTests`. Tests: `LibraryModelTests` (with the starter pieces added once, v1.17), `StarterPiecesTests`, `LibraryShelfTests`, `LibraryPlaylistsTests`, `PieceStackTests`, `StackSharingTests`, `LibraryStackTests`, `StackSyncTests`, `Baseline/PlaylistsBaselineTests`. Quality ratchet:
the folder edges of the views to Account, Import and Sources, and `LibraryModel`'s two to `Pdf` (`OtherView`,
`PieceFamily`, moved from the screen).
