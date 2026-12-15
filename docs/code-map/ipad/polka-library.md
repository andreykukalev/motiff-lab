# Code map: iPad `Workspace/PolkaLibrary/` (the library of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaLibrary`. Version 2.0's library (0041, stage 1; brief 4.1, 6.8.2, 6.8.7; canvas
B-12, B-26, B-58–B-61, B-99, B-139, B-143, P-05), built of the kit ([polka-kit](polka-kit.md)) on the kept layer
(`docs/v20-kept-layer.md`: `LibraryModel`, `LibraryShelf`'s rules, `LibrarySync`, `PieceDetailsFile`, `RecordingPiece`,
`StarterPieces`). Until the cutover it opens only in a Debug build launched with `-ml-polka`; the old interface stays the
app's.

## Files

- `PolkaLibraryRoot.swift`: `LibraryView.root` (the app's root: the old library, or under `-ml-polka` this one) and
  `PolkaLibraryRoot`, the one owner of the library's state (`LibraryModel`, `LibrarySync`, `PolkaLibraryAdding`,
  `PolkaLibraryBrowser`): the launch (the piece opened last when it opens on its notes, `opensOnNotes`), the piece screen
  ([polka-piece](polka-piece.md)) while a piece is open, the sync passes, «Загрузить сохранённые онлайн».
- `PolkaLibraryList.swift`: `PolkaLibraryList`, pure: the pieces a query finds (`LibraryShelf.apply`, its search rules)
  in groups by letter, composer or date opened, the count without the filters (B-143), `tagged`.
- `PolkaLibraryBrowser.swift`: `PolkaLibraryBrowser`: the section shown, the list made off the main thread for each
  change of the query or the pieces (the one before cancelled; signpost `library-search`), the groups folded; the
  sections write `LibraryModel.query`, the one owner of the search and filters.
- `PolkaLibraryScreen.swift`: both orientations (the column beside the list, or over it from «Разделы»), what the list
  shows (first launch, «Недавние», the pieces, nothing found), the dialogs, opening (a piece without notes is told), the
  notice; signpost `library.first-frame`. `PolkaLibraryTop.swift`: title, count, search, order, filters, «N из M»; the
  portrait bar. `PolkaLibrarySections.swift`: the column. `PolkaLibraryHeader.swift`: the search field
  (`polkaLibraryField`), the filters, the order, the tick box.
- `PolkaLibraryPieces.swift` (lazy list, pinned group headers, folding), `PolkaLibraryIndex.swift` (the letters at the
  edge), `PolkaLibraryRow.swift` (a piece's row, its tags and materials, `LibrarySource.polkaIcon`),
  `PolkaLibraryRecent.swift` («Продолжить», the recent rows, «Из чего состоит пьеса»), `PolkaLibraryEmpty.swift`
  (nothing found, none yet), `PolkaLibraryStarters.swift` (the pieces the app carries, the first launch's ways).
- `PolkaLibraryAdd.swift`: `PolkaLibraryWay` (notes, PDF, recording), `PolkaLibraryAdding` (files added one by one
  through the kept paths, what made no piece and why), «Добавить пьесу» (B-26), «Добавлены не все файлы» (B-139).
- `PolkaLibraryDetails.swift`: «Сведения о пьесе» (B-61), saved by `PieceDetailsFile.save` and
  `LibraryModel.keepPlaylists`. `PolkaLibraryDialog.swift`: the library's dialog frame.
- The words: `polkaLibrary.*` in `Workspace/Words/Workspace.{en,ru}.json`.

## The contract others may rely on

- The search's rules are the kept shelf's alone (`LibraryShelf.apply` over `LibraryEntry.folded`); nothing here
  searches a second way.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The root: the library's model, the sync, the adding, the browser (kept while a piece is open). The browser: the section,
the list, the groups folded. The screen: which dialog is open, the way picked, the notice. The query stays
`LibraryModel.query`; the piece open stays `LibraryModel.piece`.

## Baseline entries that protect it

None yet. Tests: `tests/ipad/MotiffLabTests/PolkaLibraryListTests.swift` (the search's rules, the groups, 201 pieces
within a key), `tests/ipad/MotiffLabScreens/PolkaLibraryUITests.swift` (the pictures), `PolkaPieceUITests.swift`
(Für Elise opened from the first-launch page).
