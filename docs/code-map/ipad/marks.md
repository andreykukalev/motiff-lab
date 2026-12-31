# Code map: iPad `Marks/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Marks`.

## Files

`BookmarkShelf`, `Bookmarks`, `Check`, `CheckDrawer`, `CheckModel`, `EditsLayer`, `EditsLayerSection`, `HighlightPaint`, `Marks`,
`MarksModel`, `MarksViews`, `MarksWords`, `NoteDesk`, `ReadingMarks`, `ReadingMarksViews`, `ScanReviewBlock` (`.swift`). v2.0 stage 0:
the models keep their files, their views moved to `CheckDrawer`, `EditsLayerSection`, `MarksViews` (`NoteCard`,
`LayersList`, `NotesList`) and `ReadingMarksViews`, their words to `MarksWords` (`docs/v20-kept-layer.md`).

- `BookmarkShelf.swift`: `BookmarkCategory`, `Bookmark` and `BookmarkShelf`, the typed answer of every bookmark call (moved
  out of `Bookmarks.swift` in v1.15 when the Contents took the piece's memo). `Bookmarks.swift`: `ContentsController`,
  the one owner of the open piece's bookmarks (`shelf`) and of those taken out last (`takenFrom`, `putBack`), through music-core's calls;
  what the screen asks and says of them is `PolkaPieceBookmarks` ([polka-piece](polka-piece.md)). It writes no file and draws nothing: `changed` hands
  the shelf to the notes' flags and the places' names (`PlaceNameSign`; `MarksModel.showBookmarks`). Tests: `BookmarkShelfTests`, `PolkaPieceBookmarksTests`.

- `HighlightPaint.swift` (v0.10 d-5, finding 31): what the stylus' fill does to the highlights, as a
  `Recolouring` (Platform: the highlights taken and laid, by value): a passage coloured lays it in its colour (other
  colours give way there, the same colour joins it), one all that colour already stays, and taking it off, `uncolouring`, cuts it
  where the stylus passed; `ids(of:over:)` finds by value the ids of what a change takes, so the Pen's Undo and Redo (v1.4 i-5)
  find highlights music-core laid again under new ids. `HighlightMark.notes` keeps an older file's notes for that. Pure; `Workspace/ScoreColouring.swift` sends the calls. Tests: `MotiffLabTests/HighlightPaintTests`. The
  selection menu's «Выделить цветом» (`HighlightRow`) is gone with it.

- `MarksModel.swift` (S6, ADR 0031 section 3, v0.10 d-4): `MarksModel`, the marks' state and their own rules; it reads
  nothing of the selection and is given the device's settings resolved for a piece (`DeviceSettings.resolved`). Since v1.6
  i-10b it draws and changes the marks (`draw`, `changeMarks`), the bookmarks' flags and margin notes, the layers and the
  settings followed, and what the page hides (`applyLayers`), through `MarksScore` (what Marks may not name: Check's
  drawer, the versions). The lists of layers and of the kinds of extra information (`layers`,
  `extra`) are here, which `tests/shared/i18n.test.mjs` reads. Tests: `MotiffLabTests/MarksModelTests` (fake score);
  the baseline calls `score.marksModel`.
- `NoteDesk.swift` (`MarksModel.desk`, B-67, #1305): the musician's note in words that is open: a new one over a bar (`start`, by
  `ScoreController.startNote`) or a kept one by its sign (`open`), its words (`write`), and what its closing, emptying, deleting and the way
  back do to the piece (`note.*` through `changeMarks`, one after another by `InkQueue`); its words go to the piece a second after
  they are typed; a `PieceWorkKeeping`: an open note is in the piece's file as the app is left, and nothing new is taken while the piece opens again (`rests`). `asked` brings its panel. The page draws its sign and frame (`MarksModel.notesChanged`); the panel is `PolkaPiece/PolkaNotePanel`. Tests: `NoteDeskTests`.

- `CheckModel.swift` (S6, ADR 0031 section 3, v1.6 i-8): `CheckModel`, Check's state and calls out of `ScoreController`:
  the shelf (`check`), the drawer open (`drawerOpen`), the scan's variants and crops, the variant chosen, Fix notes
  (`corrections`), «Мои правки» (`editsLayer`, `editsOn`), the note editor (`noteEditor`, `NoteEditing.swift`; its screen is B-31, a later stage), the assistant's drafts
  accepted or undone as corrections, and `editsKept`. It reads `SelectionModel` (the editor's bar), is given
  `ScanServer.jobs` (Import's) as `scanJobs`, calls music-core itself (`check`, `check.resolve`, `check.mark`,
  `check.unmark`, `corrections.*`; the three Check changes through `changeCheck`) and asks the root, through `CheckScore`,
  for the page's part: `showSpan`, `selectBars` (a mark's bars: `showMark`), `drawChecks` (the shelf's `doubtful` bars, drawn by
  `Workspace/ScoreDoubts`; the marks «что не так» and a recording's doubts are not drawn on the notes until milestone 10),
  `applyLayers`, `notesDidChange`, `showNotice`, `showProblem`. Tests:
  `MotiffLabTests/CheckModelTests` (the fake score of `MotiffLabTests/FakeCheckScore`, shared with
  `ReadingMarksTests`); the protected baseline reads it as `score.checkModel`.

- `Check.swift`: `CheckShelf` (`check`: the flags, a recording's note lengths to check, #352, the marks «что не так», `doubtful`: the bars of notes read from a PDF that may be wrong;
  `hasEntries`, which More offers Check for, `takesMarks`, `reviewed`: the reasons `enginesDisagree` and `readAgain` whose
  bar shows `ScanReviewBlock`, and the drawer's `heading` and `how`, E-sheets-1), the Check
  drawer (observes `CheckModel`; generic over what reads the marked pages again, which Workspace builds, and told by
  `marking` whether the notes take marks), and Fix notes: `NoteCorrections`, a bar's notes built from
  `CorrectionsAnswer` (`PieceCore.corrections`), listed by `CorrectionsList`.
- `ReadingMarks.swift` (v1.6 c-14b3, the 1.6 plan's decision 15): `ReadingMarkEntry` (`check`'s "marks", music-core's
  words), `ReadingMarkChoice` (what «Что не так?» offers and `check.mark`'s fields, a meter or key at its first bar),
  `WhatsWrongMenu` (the native menu, in a Check entry and the selection menu's More), `CheckFlagSign` (the amber «?»),
  `ReadingMarksSection` (the marks in Check with «Показать», «Убрать» and the reading view). Tests:
  `MotiffLabTests/ReadingMarksTests`.
- `EditsLayer.swift` (v0.6.5, «Мои правки»): `EditsLayerState`, built from `EditsLayerAnswer` (every corrections
  answer, and the open answer's "edits": "count", "layer", "moved", "unfit"), `EditsLayerSection` in «Вид» below `LayersList` (`ScoreBar`; not in the Pen palette; More's until v1.12; the switch,
  its line, the misfits with «Убрать»). `OpenPiece.openRequest` opens a project file with "edits": "piece" (the file keeps "off");
  `CheckModel.switchEdits` / `dropUnfitEdits` (`corrections.layer` / `.drop`) engrave again and save at once
  (`editsKept`).

## The contract others may rely on

While «Мои правки» is off, `editsOn` is false: no Fix notes, no note editor, no draft Accept (music-core refuses them
too). The note editor's calls send the selection's first bar, else none, and music-core answers for the piece's first
(0 for a pickup; `EditsLayerState.correctionsRequest`), never a guessed bar 1. `NoteCorrections` and
`EditsLayerState` hold only what music-core answered (`tests/contracts/facade-answers/corrections*.json`, decoded by `FacadeAnswerFixturesTests`). The rest: not recorded yet.

`MarksModel`: `draw` keeps and draws what a mark call answered (a refusal goes to the problem line); `showLayers`,
`clearOverrides` change the piece's own settings at once and keep them through music-core (`settings.override`; only
`layers.*` are read as the piece's), `showPhraseMarks` the device's choice of the phrases' marks.

## The state it owns

`CheckModel`: the Check shelf (with the marks «что не так» music-core keeps), the drawer open, the scan's review and crops, the variant chosen, the bar listed to correct,
`EditsLayerState`, the note editor (`NoteEditorState`, Platform). `MarksModel`: the marks (`MarksShelf`, `markCount`), the layers hidden, the piece's own settings, whether the phrases' marks are hidden (`phraseMarksHidden`, kept on the device,
`motiff.phraseMarks.hidden`; the old `motiff.phrases.hidden` is not read) and the player's fingering
(`fingeringHidden`, `motiff.fingering.hidden`, v1.10; hidden with all the marks too, `fingeringShown`), the bookmarks as drawn and the one gone to. The rest: not recorded yet.

`NoteDesk`: the note open (`draft`) and the one that went last.

## Baseline entries that protect it

UX baseline: `SCAN-06` (`ScanCheckBaselineTests`). Quality ratchet: `Check.swift`'s
folder edges (`Import: PageSummaryLine`, `JoinedPage`, `PhotoPagesCheck`; `Workspace: ScoreController` for the parts
about a scan's pages).
