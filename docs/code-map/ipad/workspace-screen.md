# Code map: iPad `Workspace/`, the score's screen

Part of [`workspace.md`](workspace.md) (its contract and the order of the reactions are there).

- `PanelState.swift`: `PanelState`, a pure value: the panel open (roll, Insights, Contents, Check, Sources,
  Settings, Reference, «Жесты», More), what More opened, what Expand and Sources keep. `asked(_:)` is what an action writes (an
  `Intent`), `following(_:)` one rule (a `Rule`). Tested by `PanelStateTests` against `Golden/panel-states.txt`.

- `LibraryView.swift`, `LibraryOnline.swift` (v1.6 i-11b; playlists v1.7 p-4: «Выбрать», the playlists' dialogs and
  controls, the playlists' quiet line `LibraryModel.playlistsNote`): the library's screen ([`library.md`](library.md)): `LibraryModel`
  with the account, the imports, the Reference and `PieceScreen`; `LibraryOnline` lists the copies online, shows the pieces a pass resolved with a conflict
  (`conflictLines`, E-sync-4) and asks `LibrarySync`. `LibrarySync.swift` (no interface, v2.0 stage 0): the one owner of
  the sync passes (`refresh`, the playlists file given to `CloudSync.playlists`), what they found (`online`, `overQuota`,
  `conflicts`), Get it here (`getHere`) and Delete here and online (`deleteHereAndOnline`); the screen asks for a pass. Since the library on call (spec
  `product/specs/library-on-call.md`) `LibraryView` is «Вся библиотека» with «К нотам», its sheets presented from outside
  the stack so they show over a piece too, and a sync pass runs with a piece open, leaving its file (`CloudSync.inUse`).
- `LibraryLaunch.swift`: the launch on the piece left last (`reopenLast` under `LaunchDesk`), the panel over the piece
  (`panelLayer`, `openPanel` keeps the page's picture, `openLibrary` in the environment of `PieceScreen`), and
  `replacingPiece`: a piece from the panel or Add piece takes the place of the one on screen, which goes first as Back
  took it so its screen saves; `openDemo` and `openStarter`, the example and the other pieces the app carries the same
  way, and `starterShelf` («Начать с классики» under a small library, v1.17). `FirstPiecePage.swift` (v1.12): «Начать с
  «К Элизе»» first and largest, «Начать с классики» under it (v1.17), the ways in as cards (`Import/AddRoute`) that set the library's `way`, which
  `addingPieces` presents, and the copies online while there is no piece.
- `FirstHints.swift` (v1.12): `FirstHint` (play, select, insights; v1.14 `place`, the draft's, apart from `onExample`, shown by `current(in:)`) and `FirstHints`, the one owner of which are gone on
  this iPad (`motiff.firstHints.done`), and `onExample`, the example known by its original `FurElise.musicxml` of the
  bundled example's size (`PieceSummary.isCopy`, `StarterPieces.example`); `FirstHintStrip.swift`: the hint shown now, docked in the top strip under the bar
  (`topStrip`), one height while any hint is left, never in «Фокус», on a view over the piece or in concert mode; done
  by the music starting, a selection, Insights opened (since v1.15 the third names the doors), or its ✕; its row,
  `HintStripRow`, is «Знакомство»'s too. `PieceIntro.swift` (v1.15 doors): whether the piece held work as it opened
  (`worked`: marks, bookmarks, drafts, a guitar version, read by `PieceSummary.read(_:drafts:)` from its file), the one
  owner of «Знакомство»'s line, offered on a first open and kept once shown by file name (`motiff.pieceIntro.done`;
  the walk sees it only with `-ml-screens-intro`), read by `ScoreWorkspace.introduce`, ended by `selectionChanged`,
  `fillsMap` until the map is opened (`openDna`); `PieceIntroStrip.swift`: the line
  (`lines`: sections, phrases, new bars where repeats are counted; `work`: the main places by their role in the form,
  `DnaMap.Work.Place.place`, the bars after it small, the bars alone without a form) and its ways in, after the first
  hints in `topStrip`, gone at ✕ or «Я её знаю» (E-doors-12). `DoorPath.swift` (v1.15 doors): the
  door filled once the selection was heard whole (`WholeHearing`), the first not opened, written by
  `selectionChanged`, `playerMoved`, `playerStateChanged` and the doors (E-doors-11); since v1.16 the path memory's one
  owner (decision record 0040): `load` (`ScoreWorkspace.loadPath`, before a selection comes back; none on a view only
  shown, no step kept in a project open read-only), `memory` (music-core's places, `PathAnswer`), a place worked at
  before starting from its doors, each door and the place heard whole kept by `path.step` (`keepStep`), `placesAdded`
  for the phrases' dots, `cardLine` for the library's card (E-path-1 to E-path-12); since v1.18 the door «Сам»
  (`tryFirst`), passed only by «Открыть ноты», and `tried` (music-core's `path` answer's `tried`, or passed here now),
  «Сам» advised only on a piece where it was passed.
  `ClosedNotes.swift` (v1.18 «Сначала сам»): the one owner of closed notes (`ScoreController.closedNotes`, the workspace's
  `closedNotes`): `close(selection, hands:)` (`PlayerHands`), `setHands`, `show(part)` (notes by id, a hand, the roll),
  `open`, `end` (called by `selectionChanged`, `concertChanged`, `keyShown`, `guitarShownChanged`, `viewShownOver` from
  `switchShown`, `disappeared`);
  the hands as music-core's `roll` gives them (`readClosedNotes`), so one hand closed is what «▶ Правая» plays; `changed`
  tells `closedChanged` (the page's `closed`, the roll's `hidden`); `sendClosedNow` after each render. Never saved, never in
  undo. Lane `self` only calls it (E-closed-1 to 15; tests: `ClosedNotesTests`).
  `GesturesSheet.swift`: «Жесты» from More (the `.gestures` panel, presented in `ScoreScreenReactions` beside the
  Reference), every gesture and «Показать подсказки снова».
- `PieceScreen.swift`: the screen the library opens, by what the piece is: `PdfScreen`, `RecordingScreen`, else
  `ScoreScreen`; `reopen` opens the piece's own project file again in its place, `openFile` another (v1.2, collage).
  It follows `RecognitionQueue` and puts `Platform/BackgroundReading` in its screens' environment (1.3 hotfix), and
  `readOnlyLine` for a project a newer version saved (v1.6 c-14a).
- `PdfScreen.swift` with `PdfScreenBar`, `PdfScreenReading`, `PdfScreenSources` (v1.6 i-11): the PDF piece's screen,
  mapped in [`pdf.md`](pdf.md).
- `RecordingScreen.swift` (v1.1, finding 29): a piece that is only its recording: in the top strip the score's bar (Back,
  Contents with a line that there are none yet, the title, Sources), the waveform in the room (or why not: the sound is
  missing or unreadable), `RecordingViewCapsule` on the bottom shelf (v1.7 e-2). «Распознать · Pro» in Sources makes its notes,
  and it opens again as notes.
- `RecordingWave.swift`: the levels of every 100 ms (`RecordingSound.levels(of:)`) as columns; `RecordingWaveView.swift`: them drawn, the play cursor, a tap
  seeking there (`moment`, `share`); one adjustable VoiceOver element, ±5 s. Tests: `RecordingWaveTests`.

- `ScoreWorkspace.swift`: `ScoreWorkspace`, a main-actor class: owns the screen's controllers
  (`player`, `score`, `roll`, `insights`, `assistant`, `contents`, `originals`, `sources`, `markedReading`), `panels`. `wire()` hands
  the controllers their callbacks, each a named method here (`blankTapped`, `rollPicked`, …; `mapRead`, v1.15: the
  piece's memo line kept for its «Продолжить» card, `Library/PieceMemoLines`); `change`, `apply` and
  `backToMore` write `panels`; `assistantPressed` is the pill's assistant (its last conversation, or closed; an Ask
  opens it empty). Tests: `ScoreWorkspaceTests`, `DraftsTests`; sessions: `WorkspaceScenarioTests`.
- `ScoreWorkspaceReactions.swift`: the view's `.onChange` reactions on the panels and Expand, in the
  view's order (`contentsChanged`, `focusChanged`, …), with `syncPlayheads`, `showRollPosition`, `rollPlace`.
- `ScoreWorkspaceFollowing.swift`: `following`'s reactions (`selectionChanged`, …), and
  `playRangeChanged`, `applyModel`.
- `ScoreWorkspaceLife.swift`: the screen's life: `appeared` (`wire`, the loads, the resume point, the view kept),
  `disappeared`, `scenePhaseChanged`, `save`, `keepNotesView`, the hand-over (`showPdf`, `handOverForLanguage`, v1.2
  `openElsewhere`: another piece's file in its place, for the collage toast's «Открыть»; the draft's view handed by
  `SourcesHandover.show`).
- `ScoreWorkspaceSources.swift`: `loadOriginals`, `loadSources`, `pickView` (a draft: `showDraft`), `toPdf`.
- `ScoreScreen.swift`: `ScoreScreen` holds the workspace; `ScoreScreenContent` shows it: what only the view keeps,
  `body` (v1.7 e-1: the top strip, the room, the bottom shelf), `page` (the layers in the modifiers, in their order) and
  `layers` (the web view in the room, then the selection menu, the card at a mark, the toasts, the roll in focus,
  `underStrip`, the drawer, the sheet, the Contents; `footBottom`, `footTrailing`).
- Its parts by concern, extensions of `ScoreScreenContent` (v1.6 i-9, ADR 0031 section 4):
  `ScoreScreenBars.swift` (`topStrip`: the bar or the focus bar, a draft's pill under it; `underStrip`: the recording
  heard, `ModeOptions` (the Pen's palette); `bottomShelf`: the pill with `ShelfHistory` and, while `selectionActionsShown`, `selectionActions`, `backToBar` for its chip; `askAboutPiece`, `setPieceTempo`); `ScoreScreenPanels.swift` (`SheetPlace`, `sheetPlace`, `mapOwner`, `howToPlay`: what Insights' «Как сыграть» rows do on the score, v1.15, its «Медленно» `playSlowly`, also the map's places of work; `contentsMemo`; `sideSheet` and
  what it holds, `contentsDrawer`, `PanelState.binding`); `ScoreScreenRoll.swift` (`rollDrawer`, its height by the
  handle, `rollSpan`, `expandFromDrawer`); `ScoreScreenSources.swift` (the switch of views and Sources: `ShownView`,
  `sourcesSheet`, the «В черновик» sheet, `toastsOverSelection`, `sourcing`, `pickView`, `switchShown` (a view comes and goes with no
  slide, 1.7.1), `shownViewScreen`, and `ShownSwitch`, the piece's switch in the bar of other Notes or a draft shown
  over it, E-bar-3);
  `ScoreScreenReactions.swift` (`wired`, `watching`, `checking`, `following`, with the covers and sheets they present:
  the piece map by `openDna`, the one way it opens (the piece's door, «Знакомство», the Contents' memo by
  `openMapFromContents`; plain Back to the notes), and its «Сыграть
  сразу» by `playFromMap` (v1.15; also the harmony scheme's «Сыграть самому», v1.19), a place's «Медленно» by `slowlyAt`,
  the linked PDF, the Reference, «Жесты», Settings); `HarmonySchemeArt.swift` (v1.19): `SchemeArt.reference`, the
  Reference's `ReferenceNotation` and `MiniKeyboard` with its marks, handed to the map's harmony scheme cards, which
  Insights may not name, and `ChordCard.glance`, the app's one chord card (`ChordGlance`) the score screen and the map's
  cover give through the environment.
- Its views, each in its own file, handed what they show and the actions they call, so a new layout can place them
  elsewhere without touching what they do: `ScoreBar.swift` (`TopBar` docked, at most eight targets since v1.11: Back,
  the title (the Contents), the switch, the pages, the mode (`ModeButton.swift`: `ModeButton`, `ModeGroup`), «Вид» (the page
  view, the recording notes' part, `RecordingFrameInfo.swift`, v1.8 з-6, and the layers), «Инструмент», Insights, More with
  Sources, Ask, the Circle and «Жесты» (its own sheet, v1.12; Piece DNA left it in v1.15 for the piece's door)); `Pill.swift` (Undo, Redo | Play with the place in words, the chip back to the playing, Цикл (held: «Постепенно ускорять», `Playback/CycleControl`, v1.13), ‹ › | the tempo, «Тональность» (`KeyButton`, v1.13, [key](workspace-key.md)), the
  hands, the metronome, and `SelectionActions`, the doors (v1.15: a selection's, or the piece's with none; not in «Фокус», concert mode or with the roll's drawer, `ScoreScreen.doorsShown`) | the roll, the assistant; `fits`: full (with the key's words, its name, then the key in «⋯», E-key-18), compact with «⋯», tight, then tight with one action fewer at a time, E-shelf-2; the piece's doors first, one fewer at a time into «⋯», `droppedPieceDoors`, E-doors-13; 44 pt by `itemReach`, 0 in the tempo's popover by `stripPopover`); `PillItems.swift` (`iconItem`, `wordItem`, `stepItem`, `ItemDivider`, also `DraftAssemblyPill`'s);
  `ShelfHistory.swift` (the shelf's Undo and Redo, the score's one pair: `ScoreController.undoKey`, `canUndoKey`, observing the roll for Edit notes, v1.11); `SelectionActions.swift` (the doors on the shelf, v1.15 «Путь фразы»: «Сам» (v1.18: closes the notes through `ClosedNotes` and opens the lens «Сам»; not on a guitar version), «Как сыграть», «Понять», «Своё», «Дальше» with a selection, «Карта пьесы» and «С фразы N» without, or «Продолжить · середина A» once the piece remembers a place (`goOn`, v1.16, selecting the place passed last), and «Ещё…» with Фокус, Аппликатура, Черновик and the menu's items, `ClearSelectionButton`; `offered`, `offersFingering`, `doors`, `pieceDoors`; «Что не так?» in «Ещё…» on notes read from a PDF, v1.6 c-14b3; E-doors-1 to E-doors-10); `SelectionNext.swift` («Дальше»'s steps, a typed `Move`, by the selection's own length or by phrases, clamped at the piece's end (their words `items` in `WorkspaceWords.swift`), `startPhrase` for «С фразы N», and `ScoreController.select(_:)`, which selects and reveals; tests: `ShelfTests`); `SelectionCard.swift` (the cards those actions open at the selection, placed by the page's menuPlace, nothing while none is open); `FocusBar.swift` (with `FocusShowAs`,
  `FocusRollCard`); `HearingSwitch.swift` (also the Insights sheet's); `InsightsSheet.swift`
  ([`insights.md`](insights.md)); `SourcesSheet.swift` ([`sources.md`](sources.md), v1.6 i-13); `SettingsSheet.swift`
  («Моя гитара» in «Инструмент», v1.9 и-4, v1.12; also the library's and the PDF's, [`account.md`](account.md), v1.6 i-14); `MorePanel.swift`
  (actions only since v1.12: no switch, no small print, E-more-1); `ScoreWebView.swift`
  (the page's web view, `prewarm` at launch); `NotesPicture.swift` (the notes' last picture, asked as they go to the PDF
  and not waited for, shown by `NotesPictureView` over the page held out of sight on the PDF's switch back, gone as it
  lands; `ScoreController.picture`, `holdPicture`, `keepPicture`, v1.12, E-switch-1 to E-switch-5).
- `TopBar.swift`: the bar's layout over the score and over a PDF alike: the same start in both, then the pages, then
  each view's actions; where it is short the view's note goes first, then the pages, then the actions turn compact;
  the top strip's row on every view (v1.7); every target a fingertip (`itemReach`, `BarIcon`, v1.11); `BarMoreButton` (More on every view), `BarMenuScroll` («Вид»'s and «Инструмент»'s popover, as tall as its content). `BarLeading` starts with «Библиотека» where `openLibrary` is given (the piece
  the library opened), else Back (a view shown over the piece).
- `Strips.swift` (v1.7 e-2): `Strips`, the one column of every view (the top strip round the bar, its width the
  screen's less `DockedStrip.margin`; the room; the shelf; the keyboard ignored), the read-only line under the top strip
  (`readOnlyLine`, v1.6 c-14a), `hungUnderTopStrip`; the room's `PopoverShield` while a strip's popover is open (E-popover-1, v1.17); it writes the room's frame to `Platform/PieceRoom`. Users: `ScoreScreenContent`, `PdfScreen`, `RecordingScreen`.
