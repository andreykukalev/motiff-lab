# Code map: iPad `Library/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Library`. Cut by model and views (W2.12, ADR 0031,
v1.6 i-11b); the screen that composes it is `Workspace/LibraryView` ([`workspace-screen.md`](workspace-screen.md)). Since
the library on call (spec `product/specs/library-on-call.md`, Andrei 2026-12-01) the app opens on the piece left last, the
library is a panel over it (`LibraryPanel`) and `LibraryView` is «Вся библиотека». Version 2.0's library ([polka-library](polka-library.md))
is built on the same model and shelf rules, under `-ml-polka` until the cutover.

## Files

- `LibraryModel.swift`: `LibraryModel`, the library's model (main actor, `ObservableObject`): the project files of the
  environment's folder and their summaries (`reload`, the newest reading wins; `ProjectFileCache`, each read with its drafts counted,
  `PieceSummary.read(_:drafts:)`, v1.13), the shelf made from
  them (`entries`, `composers`, `tags`, `playlists`, `query`, `picked`, and `tab`, kept in `library.tab`: another tab
  forgets the playlist picked and starts from A), the piece on screen (`piece`, which calls `pieceLeft` as it gives way
  to the library or another piece, E-concert-8, and puts it first in `recent`), the pieces opened last (`recent`,
  `continuing` for «Продолжить», `lastPiece` and `reopenLast` for the launch; a deleted piece or a file gone leaves them
  with its picture), a PDF not
  found where it lies (`away`), the line under the header (`failure`, a `LibraryProblem`, and `showProblem`) and
  `opening`; no words (v2.0 stage 0): it is made with the interface's `language`, and `LibraryWords.swift`, the old
  interface's, gives `problem`, `playlistsNote`, `text`, `init(text:)` and `openStarter(_:)` (the tag's word). Made with the folder,
  the defaults, how a file is removed and the recognition's `opened` (Import's queue, handed in), which `piece` alone
  tells the file on screen (and an open under way the file it reads).
- `LibraryShelf.swift`: the shelf's values and rules: tabs («Пьесы», «Плейлисты»), sort, query, `LibraryEntry` (and
  `LibraryEntry.of`, a line from a project file and its summary; `modified` is when it was opened, the file's
  `lastOpened`, v1.13), `LibraryPage`, search, filters, order, `byComposer` (`LibrarySection`, the panel's «По
  композитору»), the index's letters, `LibrarySource` (what a piece holds: sources, recognised notes, the player's marks,
  drafts, the guitar last; v1.13). Its words (`when`, the one «вчера» of a line, a panel row and a card;
  `LibrarySource.icon`, `label`) and `AwayReason.text` are in `LibraryWords.swift`.
- `RecentPieces.swift`: `RecentPiece`, `ContinueItem` and `RecentPieces`, the pieces opened last on this iPad, one list
  per environment's folder in the device's settings (`library.recent.<folder>`), at most nine, the cards at most eight.
- `StarterShelf.swift` (v1.17, «Начать с классики», #62): `StarterShelf`, the pieces the app carries as cards (title,
  composer and years, period and level, «В библиотеке» once a copy is here) with ⓘ «Об источнике» (`StarterSource`: the
  edition, the printed one it is based on, who typeset it, the licence and the edition's page), on the first-launch page
  and in «Вся библиотека» below `quietFrom` (5) pieces; `StarterMenu`, the same pieces in «Добавить пьесу»'s menu after
  the example. A tap is `LibraryModel.openStarter`: a copy here opens (`copy(of:)`, by the original's file name and size,
  `PieceSummary.isCopy`), else `OpenPiece.starter` adds one, titled in the interface's language with its composer and the
  tag «Классика», saved as a new piece.
- `PieceMemoLines.swift` (v1.15): the piece's memo in one line for its card, by file in the device's settings
  (`motiff.pieceMemos.<folder>`), written by `Workspace/ScoreWorkspace.mapRead` whenever the map is read, forgotten with
  the piece (`LibraryModel.forgetRecent`); beside it (`Kind.path`, v1.16) the path's line, «Середина раздела A: как
  сыграть. Дальше — понять», written by `ScoreWorkspace.keepPathLine` as the piece closes (`DoorPath.cardLine`). Tests:
  `PieceMemoLinesTests`, `DoorPathTests`.
- `PiecePictures.swift`: the pictures of «Продолжить», JPEGs in Caches/Continue/<folder>, taken from
  `Platform/PieceRoom` by the screen as the panel opens or the app goes to the background.
- `LibraryPanel.swift`: `LibraryPanelState` (the tab, order and playlist kept between openings), `LibraryPanel` («Добавить
  пьесу» a menu of the ways in handed in by the screen, `addWays`, v1.12),
  `LibraryPanelList` (the pieces by title, by composer under their names or recent; the playlists; a playlist's pieces
  numbered in its own order; the piece on screen marked) and `LibraryPanelLayer` (the dimmed notes behind, the slide from
  the left, portrait about three quarters wide; no edge swipe).
- `LibraryShelfView.swift`: the tabs, then the list with «Нет на этом iPad» at its end, or the playlists; the empty
  states; `columns`, also the online shelf's (`Account/OnlineProjects`).
- `LibraryTabs.swift`: `LibraryTabs`, `LibraryFilter`, `LibrarySearchField`, `LibraryIndex`: the ways to find a piece;
  «Для гитары» (`LibraryQuery.forGuitar`, offered by `hasGuitar`, v1.9 и-4) beside «Без нот»; a piece with a guitar
  draft has `LibrarySource.guitar` (from `PieceSummary.guitar`, music-core's summary), the last of its line's icons.
- `LibraryList.swift`: `LibraryList`, `LibraryLine` (with picking to recognise), `SourceIcons`, `LineField`, `GroupList`.
- `LibrarySwipe.swift`: a piece's actions: `LineSwipe` (the line's swipe) and `PieceActions` (the long press, Delete
  asking once more).
- `PieceCard.swift`: `ContinueShelf` («Продолжить», a row of cards; in «Вся библиотека» a card's long press is the line's
  `PieceActions`, properties and Delete, v1.13 E-lib-1) and `PieceCard` (the picture or the icon of what the
  piece is, its title, its composer or kind and when it was opened, its memo line once its map was read, v1.15, and the
  path's line under it once the piece closed with a place worked at, v1.16; `kind`, a piece that is only its recording called a
  recording, `PieceSummary.isRecordingOnly`, v1.1). `PiecePropertiesSheet.swift`: title, composer, tags, playlists.
- `AwayPieces.swift`: a piece that is only a PDF whose PDF lies elsewhere: `AwayPdf` reads it there; what the library
  asks, `AwayPieceSheet.swift`.
- Playlists (v1.7 p-4, the score-reading spec 6; the file is `Platform/PlaylistsRecord`): `LibraryPlaylists.swift`, the
  model's edits (`createPlaylist`, `renamePlaylist`, `deletePlaylist`, `addToPlaylist`, `removeFromPlaylist`,
  `movePieces`, `keepPlaylists` for the properties' checkmarks, `openPlaylist`), each through music-core;
  `PlaylistViews.swift`: `PlaylistControls`, `PlaylistAsk`, `NewPlaylistRow`, `PlaylistTools` (Add pieces, the order,
  Edit), `PlaylistOrderList` (the drag handles, VoiceOver's Move up / Move down), `PlaylistPickingBar` («Выбрать» →
  «В плейлист…»), `PlaylistMenu` (a playlist's long press); `PlaylistDialogs.swift`: the name, taken, delete and
  `AddPiecesSheet` dialogs (`playlistDialogs`); their tick box is `Platform/CheckBox`.

## The contract others may rely on

- Every way of opening a piece goes through the model: `open(_:)` (Files, Add piece), `openStarter` (Für Elise and the other pieces the app carries), `openDownloaded`
  (Get it here, the download run inside the opening), `openProject` (a line, a folder's piece), `openFound`,
  `openFile(_:at:)` (a screen's file in its place, the language's reopen) and `switchView(from:to:)` (PDF | Notes, only
  from the screen shown). One at a time (`openOnce`, E-library-4): an ask meanwhile does nothing.
- A piece opened from Files (or the example) is saved as a new project file named by its title, `OpenPiece.title`
  (`ProjectFiles.newURL`; v1.5 r-2b), not by the file it came from: the score's, else since v1.13 the file's name as
  music-core cleans it (`FileNameDetails.CleanTitle`; a recording or a picture too); existing files keep their names. A PDF this iPad
  cannot show is refused by `OpenPiece.open` before it becomes a piece (E-library-2). What Files offers is
  `OpenPiece.openable`.
- `delete(_:)` is the one way a piece is deleted: a file that cannot be removed keeps its line and the library says why
  (E-library-5). The screen calls it through `Workspace/LibrarySync.deleteHereAndOnline`, which marks the piece's
  online copy to go (`CloudSync.markDeletedHere`, v1.6 c-17b) and starts a pass.

## PDF | Notes (lifecycle, `../ui-review-2026-11.md`)

- `switchView` → `openFile` → `show`: opens the other view, reads only that file's summary, closes the old piece
  (`ClosedPieces`) as its screen gives way, swaps `piece`. The screens' own `handingOver` only keeps their save before
  they ask. The screen's model is set in its `init` (`ScoreController()` in Navigate, the handed `SourcesHandover.layers`),
  never after an await; `sources.reopen` (it holds the screen) is set only while the screen's `.task` is not cancelled,
  and `onDisappear` clears it.
- `MotiffLabScreens/SwitchUITests` (with `SWITCH_TEST`) switches it again and again; the Debug probe `ScreensProbe`
  (`Platform/ScreensHook.swift`) gives each switch's phases, from which it logs «shown» (the phase `picture`, else the
  last) and «live» (the last but the picture's `snap…` and the roll's `roll…`; `Probe.switchTimes`, v1.12), and each
  way's medians on its own (before 1.12 one median of both ways: the quickest switch to the notes).
- Quick (v1.12 switch-speed, the lead's decision 3): the notes' last picture over the page until it lands
  (`Workspace/NotesPicture`, asked as the notes go and not waited for), the samples read once (`Instrument.samples`);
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
- A playlist picked opens in its own order (`LibrarySort.own`, `LibraryGroup.order`); an empty one stays.

## The state it owns

`LibraryModel` alone writes the files' list, the summaries, the shelf, the playlists shown, the piece on screen, the pieces opened last and `opening`; the views get
bindings to `tab`, `query`, `picked`, `piece` (Back) and `away`. The screen keeps only what it presents (sheets, the
search's focus, picking to recognise) and the copies online.

## Baseline entries that protect it

UX baseline: `VIEW-01`, `VIEW-02` (switching PDF | Notes), `ADD-01` (reads `AddPieceWay.openable`), `ADD-03`, `LIB-01`, `LIB-02` (the first-launch page; «Начать с классики» since v1.17); `PieceCard.kind` is read by `Baseline/AddPieceBaselineTests`. Tests: `LibraryModelTests` (with the starter pieces added once, v1.17), `StarterPiecesTests`, `LibraryShelfTests`, `LibraryPlaylistsTests`, `Baseline/PlaylistsBaselineTests`. Quality ratchet:
the folder edges of the views to Account, Import and Sources, and `LibraryModel`'s three to `Pdf` (`Landing`,
`OtherView`, `PieceFamily`, moved from the screen).
